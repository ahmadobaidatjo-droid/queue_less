import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/service_queue.dart';
import '../../domain/entities/queue_ticket.dart';
import '../../domain/repositories/queue_repository.dart';
import '../models/queue_model.dart';
import '../models/ticket_model.dart';
import '../../../../core/enums/enums.dart';
import '../../../../core/errors/failures.dart';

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
    await _ticketsCollection.doc(ticketId).update({
      'status': TicketStatus.cancelled.name,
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
      estimatedServiceTimeMinutes: estimatedServiceTimeMinutes,
      location: location,
      createdAt: DateTime.now(),
    );
    await docRef.set(queueModel.toMap());
    return queueModel;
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

    // SingleField equality on queueId only (no composite index). Filter locally.
    final snapshot =
        await _ticketsCollection.where('queueId', isEqualTo: queueId).get();

    QueryDocumentSnapshot? nextDoc;
    TicketModel? nextTicket;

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
      throw const QueueFailure('No more tickets in queue');
    }

    final batch = _firestore.batch();

    for (final doc in snapshot.docs) {
      final t = TicketModel.fromDocument(doc);
      if (t.status == TicketStatus.serving) {
        batch.update(doc.reference, {
          'status': TicketStatus.served.name,
          'servedAt': Timestamp.now(),
        });
      }
    }

    batch.update(nextDoc.reference, {
      'status': TicketStatus.serving.name,
      'calledAt': Timestamp.now(),
    });

    batch.update(_queuesCollection.doc(queueId), {
      'currentServingNumber': nextTicket.ticketNumber,
    });

    await batch.commit();
  }

  @override
  Future<void> completeServing(String queueId, String ticketId) async {
    await _ticketsCollection.doc(ticketId).update({
      'status': TicketStatus.served.name,
      'servedAt': Timestamp.now(),
    });
  }

  @override
  Future<void> markNoShow(String queueId, String ticketId) async {
    await _ticketsCollection.doc(ticketId).update({
      'status': TicketStatus.noShow.name,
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
    await _queuesCollection.doc(queueId).update({'isActive': false});
    final waiting = await _ticketsCollection
        .where('queueId', isEqualTo: queueId)
        .where('status', isEqualTo: TicketStatus.waiting.name)
        .get();

    const batchSize = 400;
    final all = waiting.docs;
    for (var i = 0; i < all.length; i += batchSize) {
      final end =
          (i + batchSize < all.length) ? i + batchSize : all.length;
      final batch = _firestore.batch();
      for (var j = i; j < end; j++) {
        batch.update(all[j].reference, {
          'status': TicketStatus.cancelled.name,
        });
      }
      await batch.commit();
    }
  }

  @override
  Future<void> leaderRemoveWaitingTicket(String ticketId) async {
    await cancelTicket(ticketId);
  }
}
