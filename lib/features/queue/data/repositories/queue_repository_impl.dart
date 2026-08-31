import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/service_queue.dart';
import '../../domain/entities/queue_ticket.dart';
import '../../domain/repositories/queue_repository.dart';
import '../models/queue_model.dart';
import '../models/ticket_model.dart';
import '../../../../core/enums/enums.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/utils/validation_limits.dart';

class QueueRepositoryImpl implements QueueRepository {
  final FirebaseFirestore _firestore;

  QueueRepositoryImpl({required FirebaseFirestore firestore})
      : _firestore = firestore;

  CollectionReference get _queuesCollection => _firestore.collection('queues');
  CollectionReference get _ticketsCollection => _firestore.collection('tickets');

  /// Single equality on `isActive` so no composite index is required; sort locally.
  @override
  Stream<List<ServiceQueue>> getActiveQueues() {
    return _queuesCollection
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => QueueModel.fromDocument(doc))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Same query as [getActiveQueues] with category filtered in memory — avoids compound indexes.
  @override
  Stream<List<ServiceQueue>> getQueuesByCategory(QueueCategory category) {
    return _queuesCollection
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => QueueModel.fromDocument(doc))
          .where((q) => q.category == category)
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  @override
  Stream<ServiceQueue> getQueueStream(String queueId) {
    return _queuesCollection
        .doc(queueId)
        .snapshots()
        .map((doc) => QueueModel.fromDocument(doc));
  }

  @override
  Future<ServiceQueue> getQueue(String queueId) async {
    final doc = await _queuesCollection.doc(queueId).get();
    if (!doc.exists) throw const QueueFailure('Queue not found');
    return QueueModel.fromDocument(doc);
  }

  @override
  Future<QueueTicket> joinQueue({
    required String queueId,
    required String userId,
    required String userName,
  }) async {
    final existingTickets = await _ticketsCollection
        .where('queueId', isEqualTo: queueId)
        .where('userId', isEqualTo: userId)
        .where('status', whereIn: [
          TicketStatus.waiting.name,
          TicketStatus.serving.name,
        ])
        .get();

    if (existingTickets.docs.isNotEmpty) {
      throw const QueueFailure(
          'You already have an active ticket in this queue');
    }

    return _firestore.runTransaction((transaction) async {
      final queueDoc = await transaction.get(_queuesCollection.doc(queueId));
      if (!queueDoc.exists) throw const QueueFailure('Queue not found');

      final queue = QueueModel.fromDocument(queueDoc);
      if (!queue.isActive) throw const QueueFailure('Queue is not active');

      final newTicketNumber = queue.lastTicketNumber + 1;
      final now = DateTime.now();

      transaction.update(_queuesCollection.doc(queueId), {
        'lastTicketNumber': newTicketNumber,
      });

      final ticketRef = _ticketsCollection.doc();
      final ticketModel = TicketModel(
        id: ticketRef.id,
        queueId: queueId,
        queueName: queue.name,
        userId: userId,
        userName: userName,
        ticketNumber: newTicketNumber,
        status: TicketStatus.waiting,
        joinedAt: now,
      );

      transaction.set(ticketRef, ticketModel.toMap());
      return ticketModel;
    });
  }

  @override
  Future<void> cancelTicket(String ticketId) async {
    final ticketRef = _ticketsCollection.doc(ticketId);

    await _firestore.runTransaction((tx) async {
      final ticketSnap = await tx.get(ticketRef);
      if (!ticketSnap.exists) return;
      final ticket = TicketModel.fromDocument(ticketSnap);

      // Already terminal — nothing to do.
      if (ticket.status == TicketStatus.cancelled ||
          ticket.status == TicketStatus.served ||
          ticket.status == TicketStatus.noShow) {
        return;
      }

      // Was the ticket sitting in the waiting line ahead of the counter?
      // If so, removing it shrinks the visible waiting count by one.
      final wasWaitingInLine = ticket.status == TicketStatus.waiting;

      DocumentReference? queueRef;
      QueueModel? queue;
      if (wasWaitingInLine) {
        queueRef = _queuesCollection.doc(ticket.queueId);
        final queueSnap = await tx.get(queueRef);
        if (queueSnap.exists) {
          queue = QueueModel.fromDocument(queueSnap);
        }
      }

      tx.update(ticketRef, {
        'status': TicketStatus.cancelled.name,
      });

      if (wasWaitingInLine &&
          queue != null &&
          queueRef != null &&
          ticket.ticketNumber > queue.currentServingNumber) {
        tx.update(queueRef, {
          'cancelledWaitingCount': queue.cancelledWaitingCount + 1,
        });
      }
    });
  }

  /// Single equality on `userId` only (no composite index). Sort locally.
  @override
  Stream<List<QueueTicket>> getUserTickets(String userId) {
    return _ticketsCollection
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => TicketModel.fromDocument(doc))
          .toList();
      list.sort((a, b) => b.joinedAt.compareTo(a.joinedAt));
      return list;
    });
  }

  @override
  Stream<List<QueueTicket>> getActiveUserTickets(String userId) {
    return _ticketsCollection
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => TicketModel.fromDocument(doc))
          .where((t) => t.isActive)
          .toList();
      list.sort((a, b) => b.joinedAt.compareTo(a.joinedAt));
      return list;
    });
  }

  @override
  Stream<QueueTicket> getTicketStream(String ticketId) {
    return _ticketsCollection
        .doc(ticketId)
        .snapshots()
        .map((doc) => TicketModel.fromDocument(doc));
  }

  /// No OR + orderBy (avoids composite indexes). Two equality-only listeners, merged + sorted in memory.
  @override
  Stream<List<ServiceQueue>> getLedQueues(String userId) {
    return Stream<List<ServiceQueue>>.multi((controller) {
      var byAdmin = <String, ServiceQueue>{};
      var byLeader = <String, ServiceQueue>{};

      void emit() {
        if (controller.isClosed) return;
        final merged = <String, ServiceQueue>{...byAdmin, ...byLeader};
        final list = merged.values.toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        controller.add(list);
      }

      final subAdmin = _queuesCollection
          .where('adminId', isEqualTo: userId)
          .snapshots()
          .listen(
            (snap) {
              byAdmin = {
                for (final d in snap.docs) d.id: QueueModel.fromDocument(d),
              };
              emit();
            },
            onError: controller.addError,
          );

      final subLeader = _queuesCollection
          .where('leaderId', isEqualTo: userId)
          .snapshots()
          .listen(
            (snap) {
              byLeader = {
                for (final d in snap.docs) d.id: QueueModel.fromDocument(d),
              };
              emit();
            },
            onError: controller.addError,
          );

      controller.onCancel = () {
        subAdmin.cancel();
        subLeader.cancel();
      };
    });
  }

  @override
  Future<ServiceQueue> createQueue({
    required String name,
    required String description,
    required QueueCategory category,
    required String leaderId,
    required String leaderName,
    required int estimatedServiceTimeMinutes,
    int serviceCounters = 1,
    String? location,
  }) async {
    final docRef = _queuesCollection.doc();
    final queueModel = QueueModel(
      id: docRef.id,
      name: name,
      description: description,
      category: category,
      leaderId: leaderId,
      leaderName: leaderName,
      isActive: true,
      lastTicketNumber: 0,
      currentServingNumber: 0,
      estimatedServiceTimeMinutes: estimatedServiceTimeMinutes
          .clamp(
            ValidationLimits.minServiceMinutes,
            ValidationLimits.maxServiceMinutes,
          )
          .toInt(),
      serviceCounters: serviceCounters
          .clamp(
            ValidationLimits.minServiceCounters,
            ValidationLimits.maxServiceCounters,
          )
          .toInt(),
      location: location,
      createdAt: DateTime.now(),
    );
    await docRef.set(queueModel.toMap());
    return queueModel;
  }

  @override
  Future<void> updateServiceCounters(String queueId, int counters) async {
    final clamped = counters
        .clamp(
          ValidationLimits.minServiceCounters,
          ValidationLimits.maxServiceCounters,
        )
        .toInt();
    await _queuesCollection.doc(queueId).update({
      'serviceCounters': clamped,
    });
  }

  @override
  Future<void> updateQueue(ServiceQueue queue) async {
    final model = QueueModel.fromEntity(queue);
    await _queuesCollection.doc(queue.id).update(model.toMap());
  }

  @override
  Future<void> deleteQueue(String queueId) async {
    final waitingTickets = await _ticketsCollection
        .where('queueId', isEqualTo: queueId)
        .where('status', isEqualTo: TicketStatus.waiting.name)
        .get();

    final batch = _firestore.batch();
    for (final doc in waitingTickets.docs) {
      batch.update(doc.reference, {'status': TicketStatus.cancelled.name});
    }
    batch.delete(_queuesCollection.doc(queueId));
    await batch.commit();
  }

  @override
  Future<void> callNext(String queueId) async {
    final queueDoc = await _queuesCollection.doc(queueId).get();
    if (!queueDoc.exists) throw const QueueFailure('Queue not found');

    final queue = QueueModel.fromDocument(queueDoc);

    // Capacity gate — multi-counter queues can have several tickets in
    // `serving` at once, but never more than the configured number.
    if (queue.isAtCapacity) {
      throw QueueFailure(
        'All ${queue.effectiveCounters} '
        '${queue.effectiveCounters == 1 ? "counter is" : "counters are"} '
        'busy. Mark a customer Done or No-show first.',
      );
    }

    // SingleField equality on queueId only (no composite index). Filter locally.
    final snapshot =
        await _ticketsCollection.where('queueId', isEqualTo: queueId).get();

    QueryDocumentSnapshot? nextDoc;
    TicketModel? nextTicket;
    final now = DateTime.now();

    for (final doc in snapshot.docs) {
      final t = TicketModel.fromDocument(doc);
      if (t.status != TicketStatus.waiting) continue;
      if (t.ticketNumber <= queue.currentServingNumber) continue;
      if (nextTicket == null || t.ticketNumber < nextTicket.ticketNumber) {
        nextTicket = t;
        nextDoc = doc;
      }
    }

    if (nextDoc == null || nextTicket == null) {
      // No callable ticket exists. Re-sync the waiting counter so a stale
      // `lastTicketNumber - currentServingNumber` no longer shows phantom
      // people in line.
      final phantom =
          queue.lastTicketNumber - queue.currentServingNumber;
      if (phantom > queue.cancelledWaitingCount) {
        await _queuesCollection.doc(queueId).update({
          'cancelledWaitingCount': phantom < 0 ? 0 : phantom,
        });
      }
      throw const QueueFailure('No more tickets in queue');
    }

    // Cancelled tickets strictly between the old counter and the next ticket
    // are now "behind" the counter — they were previously counted in
    // `cancelledWaitingCount` as ahead-of-line, so we must release them when
    // the counter jumps past them.
    final newCurrent = nextTicket.ticketNumber;
    final oldCurrent = queue.currentServingNumber;
    final cancelledNowPassed = snapshot.docs.where((d) {
      final t = TicketModel.fromDocument(d);
      return t.status == TicketStatus.cancelled &&
          t.ticketNumber > oldCurrent &&
          t.ticketNumber < newCurrent;
    }).length;

    final batch = _firestore.batch();

    batch.update(nextDoc.reference, {
      'status': TicketStatus.serving.name,
      'calledAt': Timestamp.fromDate(now),
    });

    final queueUpdate = <String, dynamic>{
      'currentServingNumber': nextTicket.ticketNumber,
      'currentlyServingCount': queue.currentlyServingCount + 1,
    };
    if (cancelledNowPassed > 0) {
      final newCancelled =
          queue.cancelledWaitingCount - cancelledNowPassed;
      queueUpdate['cancelledWaitingCount'] =
          newCancelled < 0 ? 0 : newCancelled;
    }

    batch.update(_queuesCollection.doc(queueId), queueUpdate);

    await batch.commit();
  }

  @override
  Future<void> completeServing(String queueId, String ticketId) async {
    final ticketRef = _ticketsCollection.doc(ticketId);
    final queueRef = _queuesCollection.doc(queueId);

    await _firestore.runTransaction((tx) async {
      final ticketSnap = await tx.get(ticketRef);
      if (!ticketSnap.exists) return;
      final ticket = TicketModel.fromDocument(ticketSnap);
      if (ticket.status == TicketStatus.served) return;

      // Always read the queue when the ticket is in serving status, so we can
      // both maintain the rolling average and decrement the live "being served"
      // counter atomically.
      final wasServing = ticket.status == TicketStatus.serving;

      QueueModel? queue;
      if (wasServing || ticket.calledAt != null) {
        final queueSnap = await tx.get(queueRef);
        if (queueSnap.exists) {
          queue = QueueModel.fromDocument(queueSnap);
        }
      }

      final now = DateTime.now();
      tx.update(ticketRef, {
        'status': TicketStatus.served.name,
        'servedAt': Timestamp.fromDate(now),
      });

      final queueUpdate = <String, dynamic>{};
      if (queue != null && ticket.calledAt != null) {
        final secs = now.difference(ticket.calledAt!).inMilliseconds / 1000.0;
        if (secs > 0) {
          final newCount = queue.servedTicketsCount + 1;
          final newAvg = ((queue.averageServiceTimeSeconds *
                      queue.servedTicketsCount) +
                  secs) /
              newCount;
          queueUpdate['averageServiceTimeSeconds'] = newAvg;
          queueUpdate['servedTicketsCount'] = newCount;
        }
      }
      if (wasServing && queue != null) {
        final next = queue.currentlyServingCount - 1;
        queueUpdate['currentlyServingCount'] = next < 0 ? 0 : next;
      }
      if (queueUpdate.isNotEmpty) {
        tx.update(queueRef, queueUpdate);
      }
    });
  }

  @override
  Future<void> markNoShow(String queueId, String ticketId) async {
    final ticketRef = _ticketsCollection.doc(ticketId);
    final queueRef = _queuesCollection.doc(queueId);

    await _firestore.runTransaction((tx) async {
      final ticketSnap = await tx.get(ticketRef);
      if (!ticketSnap.exists) return;
      final ticket = TicketModel.fromDocument(ticketSnap);
      if (ticket.status == TicketStatus.noShow) return;

      final wasServing = ticket.status == TicketStatus.serving;
      QueueModel? queue;
      if (wasServing) {
        final queueSnap = await tx.get(queueRef);
        if (queueSnap.exists) queue = QueueModel.fromDocument(queueSnap);
      }

      tx.update(ticketRef, {
        'status': TicketStatus.noShow.name,
      });

      if (wasServing && queue != null) {
        final next = queue.currentlyServingCount - 1;
        tx.update(queueRef, {
          'currentlyServingCount': next < 0 ? 0 : next,
        });
      }
    });
  }

  /// Single equality on `queueId` only (no composite index). Sort locally.
  @override
  Stream<List<QueueTicket>> getQueueTickets(String queueId) {
    return _ticketsCollection
        .where('queueId', isEqualTo: queueId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => TicketModel.fromDocument(doc))
          .toList();
      list.sort((a, b) => a.ticketNumber.compareTo(b.ticketNumber));
      return list;
    });
  }

  @override
  Future<void> toggleQueueActive(String queueId, bool isActive) async {
    await _queuesCollection.doc(queueId).update({'isActive': isActive});
  }

  @override
  Future<void> closeQueueForToday(String queueId) async {
    final queueRef = _queuesCollection.doc(queueId);
    final queueSnap = await queueRef.get();
    if (!queueSnap.exists) return;
    final queue = QueueModel.fromDocument(queueSnap);

    // Single-equality query — no composite index needed. Filter locally.
    final ticketsSnap = await _ticketsCollection
        .where('queueId', isEqualTo: queueId)
        .get();

    final waitingDocs = <QueryDocumentSnapshot>[];
    final servingDocs = <QueryDocumentSnapshot>[];
    final servedDurationsSeconds = <double>[];
    final now = DateTime.now();

    for (final doc in ticketsSnap.docs) {
      final t = TicketModel.fromDocument(doc);
      if (t.status == TicketStatus.waiting) {
        waitingDocs.add(doc);
      } else if (t.status == TicketStatus.serving) {
        servingDocs.add(doc);
        if (t.calledAt != null) {
          final secs = now.difference(t.calledAt!).inMilliseconds / 1000.0;
          if (secs > 0) servedDurationsSeconds.add(secs);
        }
      }
    }

    // Cancel everyone still waiting in chunks (Firestore batch limit ≈ 500).
    const batchSize = 400;
    for (var i = 0; i < waitingDocs.length; i += batchSize) {
      final end = (i + batchSize < waitingDocs.length)
          ? i + batchSize
          : waitingDocs.length;
      final batch = _firestore.batch();
      for (var j = i; j < end; j++) {
        batch.update(waitingDocs[j].reference, {
          'status': TicketStatus.cancelled.name,
        });
      }
      await batch.commit();
    }

    // Auto-complete anyone still being served — closing for today implies
    // they're done. Their duration feeds into the rolling average so the
    // analytics keep getting more accurate over time.
    if (servingDocs.isNotEmpty) {
      final batch = _firestore.batch();
      for (final doc in servingDocs) {
        batch.update(doc.reference, {
          'status': TicketStatus.served.name,
          'servedAt': Timestamp.fromDate(now),
        });
      }
      await batch.commit();
    }

    // Reset the day's counters so reopening tomorrow starts at #1.
    // Rolling-average data is intentionally preserved (it's cumulative
    // across days). The plain on/off switch does NOT touch any of this —
    // it only flips `isActive`.
    final reset = <String, dynamic>{
      'isActive': false,
      'lastTicketNumber': 0,
      'currentServingNumber': 0,
      'cancelledWaitingCount': 0,
      'currentlyServingCount': 0,
    };
    if (servedDurationsSeconds.isNotEmpty) {
      final addedCount = servedDurationsSeconds.length;
      final addedSum =
          servedDurationsSeconds.fold<double>(0, (s, v) => s + v);
      final newCount = queue.servedTicketsCount + addedCount;
      final newAvg = ((queue.averageServiceTimeSeconds *
                  queue.servedTicketsCount) +
              addedSum) /
          newCount;
      reset['averageServiceTimeSeconds'] = newAvg;
      reset['servedTicketsCount'] = newCount;
    }
    await queueRef.update(reset);
  }

  @override
  Future<void> leaderRemoveWaitingTicket(String ticketId) async {
    await cancelTicket(ticketId);
  }

  @override
  Future<void> clearTicketHistory(String userId) async {
    final snap = await _ticketsCollection
        .where('userId', isEqualTo: userId)
        .get();

    final past = snap.docs
        .where((d) => !TicketModel.fromDocument(d).isActive)
        .toList();
    if (past.isEmpty) return;

    const batchSize = 400;
    for (var i = 0; i < past.length; i += batchSize) {
      final end = (i + batchSize < past.length) ? i + batchSize : past.length;
      final batch = _firestore.batch();
      for (var j = i; j < end; j++) {
        batch.delete(past[j].reference);
      }
      await batch.commit();
    }
  }

  @override
  Future<void> recalibrateWaitingCount(String queueId) async {
    final queueRef = _queuesCollection.doc(queueId);
    final queueSnap = await queueRef.get();
    if (!queueSnap.exists) return;
    final queue = QueueModel.fromDocument(queueSnap);

    // Single-equality query on queueId only — no composite index needed.
    final ticketsSnap = await _ticketsCollection
        .where('queueId', isEqualTo: queueId)
        .get();
    final tickets =
        ticketsSnap.docs.map((d) => TicketModel.fromDocument(d)).toList();

    final actualWaitingAhead = tickets
        .where((t) =>
            t.status == TicketStatus.waiting &&
            t.ticketNumber > queue.currentServingNumber)
        .length;
    final actualServing =
        tickets.where((t) => t.status == TicketStatus.serving).length;

    final span = queue.lastTicketNumber - queue.currentServingNumber;
    final desiredCancelled = span - actualWaitingAhead;
    final clampedCancelled = desiredCancelled < 0 ? 0 : desiredCancelled;

    final patch = <String, dynamic>{};
    if (clampedCancelled != queue.cancelledWaitingCount) {
      patch['cancelledWaitingCount'] = clampedCancelled;
    }
    if (actualServing != queue.currentlyServingCount) {
      patch['currentlyServingCount'] = actualServing;
    }
    if (patch.isNotEmpty) {
      await queueRef.update(patch);
    }
  }
}
