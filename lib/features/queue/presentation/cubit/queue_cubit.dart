import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/queue_ticket.dart';
import '../../domain/repositories/queue_repository.dart';
import 'queue_state.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/enums/enums.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/notifications/queue_notification_service.dart';

class QueueCubit extends Cubit<QueueState> {
  final QueueRepository _queueRepository;
  final QueueNotificationService _notifications;
  StreamSubscription? _queuesSubscription;
  StreamSubscription? _ticketsSubscription;
  StreamSubscription? _ledQueuesSubscription;
  StreamSubscription? _managedTicketsSubscription;
  final Map<String, StreamSubscription> _activeQueueTicketWatchers = {};
  final Map<String, List<QueueTicket>> _ticketsByQueueId = {};
  final Set<String> _notifiedAlmostIds = {};
  final Set<String> _notifiedTurnIds = {};
  final Set<String> _notifiedEndedIds = {};
  final Set<String> _selfCancelledIds = {};
  final Map<String, TicketStatus> _lastTicketStatus = {};
  String? _watchingUserId;
  bool _notificationsPrimed = false;

  QueueCubit({
    required QueueRepository queueRepository,
    required QueueNotificationService notifications,
  })  : _queueRepository = queueRepository,
        _notifications = notifications,
        super(const QueueState());

  void loadQueues() {
    emit(state.copyWith(isLoading: true, clearError: true));
    _queuesSubscription?.cancel();
    _queuesSubscription = _queueRepository.getActiveQueues().listen(
      (queues) {
        emit(state.copyWith(queues: queues, isLoading: false));
      },
      onError: (error) {
        emit(state.copyWith(
          isLoading: false,
          errorMessage: 'Failed to load queues',
        ));
      },
    );
  }

  void filterByCategory(QueueCategory? category) {
    _queuesSubscription?.cancel();
    if (category == null) {
      emit(state.copyWith(clearCategory: true, isLoading: true));
      _queuesSubscription = _queueRepository.getActiveQueues().listen(
            (queues) =>
                emit(state.copyWith(queues: queues, isLoading: false)),
            onError: (_) => emit(state.copyWith(
              isLoading: false,
              errorMessage: 'Failed to load queues',
            )),
          );
    } else {
      emit(state.copyWith(selectedCategory: category, isLoading: true));
      _queuesSubscription =
          _queueRepository.getQueuesByCategory(category).listen(
                (queues) =>
                    emit(state.copyWith(queues: queues, isLoading: false)),
                onError: (_) => emit(state.copyWith(
                  isLoading: false,
                  errorMessage: 'Failed to load queues',
                )),
              );
    }
  }

  void loadUserTickets(String userId) {
    if (_watchingUserId != userId) {
      _watchingUserId = userId;
      _notificationsPrimed = false;
      _notifiedAlmostIds.clear();
      _notifiedTurnIds.clear();
      _notifiedEndedIds.clear();
      _selfCancelledIds.clear();
      _lastTicketStatus.clear();
    }
    _ticketsSubscription?.cancel();
    _ticketsSubscription = _queueRepository.getUserTickets(userId).listen(
      (tickets) {
        emit(state.copyWith(userTickets: tickets));
        _syncActiveQueueWatchers();
        _evaluateQueueNotifications();
      },
      onError: (error) {
        emit(state.copyWith(errorMessage: 'Failed to load tickets'));
      },
    );
  }

  void loadLedQueues(String userId) {
    emit(state.copyWith(
      isLedQueuesLoading: true,
      clearLedQueuesError: true,
    ));
    _ledQueuesSubscription?.cancel();
    _ledQueuesSubscription = _queueRepository.getLedQueues(userId).listen(
      (list) {
        emit(state.copyWith(
          ledQueues: list,
          isLedQueuesLoading: false,
          clearLedQueuesError: true,
        ));
      },
      onError: (_) {
        emit(state.copyWith(
          isLedQueuesLoading: false,
          ledQueuesError:
              'Could not load your queues. Check your connection and Firestore indexes.',
        ));
      },
    );
  }

  void loadManagedQueueTickets(String queueId) {
    _managedTicketsSubscription?.cancel();
    _managedTicketsSubscription =
        _queueRepository.getQueueTickets(queueId).listen(
      (tickets) {
        emit(state.copyWith(managedQueueTickets: tickets));
      },
      onError: (_) {
        emit(state.copyWith(errorMessage: 'Failed to load tickets'));
      },
    );
  }

  void clearManagedTickets() {
    _managedTicketsSubscription?.cancel();
    _managedTicketsSubscription = null;
    emit(state.copyWith(clearManagedTickets: true));
  }

  Future<void> joinQueue({
    required String queueId,
    required String userId,
    required String userName,
  }) async {
    emit(state.copyWith(isLoading: true, clearError: true, clearSuccess: true));
    try {
      await _queueRepository.joinQueue(
        queueId: queueId,
        userId: userId,
        userName: userName,
      );
      emit(state.copyWith(
        isLoading: false,
        successMessage: 'Successfully joined the queue!',
      ));
    } on QueueFailure catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.message));
    } catch (e) {
      emit(state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to join queue. Please try again.',
      ));
    }
  }

  Future<void> cancelTicket(String ticketId) async {
    _selfCancelledIds.add(ticketId);
    try {
      await _queueRepository.cancelTicket(ticketId);
      emit(state.copyWith(successMessage: 'Ticket cancelled'));
    } catch (e) {
      _selfCancelledIds.remove(ticketId);
      emit(state.copyWith(errorMessage: 'Failed to cancel ticket'));
    }
  }

  Future<void> createQueue({
    required String name,
    required String description,
    required QueueCategory category,
    required String leaderId,
    required String leaderName,
    required int estimatedServiceTimeMinutes,
    int serviceCounters = 1,
    String? location,
  }) async {
    emit(state.copyWith(
      isCreatingQueue: true,
      clearError: true,
      clearSuccess: true,
    ));
    try {
      await _queueRepository.createQueue(
        name: name,
        description: description,
        category: category,
        leaderId: leaderId,
        leaderName: leaderName,
        estimatedServiceTimeMinutes: estimatedServiceTimeMinutes,
        serviceCounters: serviceCounters,
        location: location,
      );
      emit(state.copyWith(
        isCreatingQueue: false,
        successMessage: 'Queue created successfully!',
      ));
    } catch (e) {
      emit(state.copyWith(
        isCreatingQueue: false,
        errorMessage: 'Failed to create queue',
      ));
    }
  }

  Future<void> updateServiceCounters(String queueId, int counters) async {
    try {
      await _queueRepository.updateServiceCounters(queueId, counters);
      emit(state.copyWith(successMessage: 'Counters updated'));
    } catch (_) {
      emit(state.copyWith(errorMessage: 'Could not update counters'));
    }
  }

  Future<void> callNext(String queueId) async {
    try {
      await _queueRepository.callNext(queueId);
      emit(state.copyWith(successMessage: 'Called next in queue'));
    } on QueueFailure catch (e) {
      emit(state.copyWith(errorMessage: e.message));
    } on FirebaseException catch (e) {
      emit(state.copyWith(
        errorMessage: e.message?.isNotEmpty == true
            ? e.message!
            : 'Failed to call next',
      ));
    } catch (_) {
      emit(state.copyWith(errorMessage: 'Failed to call next'));
    }
  }

  Future<void> completeServing(String queueId, String ticketId) async {
    try {
      await _queueRepository.completeServing(queueId, ticketId);
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Failed to complete serving'));
    }
  }

  Future<void> markNoShow(String queueId, String ticketId) async {
    try {
      await _queueRepository.markNoShow(queueId, ticketId);
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Failed to mark no-show'));
    }
  }

  Future<void> toggleQueueActive(String queueId, bool isActive) async {
    try {
      await _queueRepository.toggleQueueActive(queueId, isActive);
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Failed to update queue status'));
    }
  }

  Future<void> deleteQueue(String queueId) async {
    try {
      await _queueRepository.deleteQueue(queueId);
      emit(state.copyWith(successMessage: 'Queue deleted'));
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Failed to delete queue'));
    }
  }

  Future<void> closeQueueForToday(String queueId) async {
    try {
      await _queueRepository.closeQueueForToday(queueId);
      emit(state.copyWith(
        successMessage:
            'Queue closed for today — no new joins; waiting line cleared.',
      ));
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Could not close queue for today'));
    }
  }

  Future<void> leaderRemoveWaitingTicket(String ticketId) async {
    try {
      await _queueRepository.leaderRemoveWaitingTicket(ticketId);
      emit(state.copyWith(successMessage: 'Removed from queue'));
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Could not remove ticket'));
    }
  }

  /// Re-subscribes to the user's tickets stream. Useful for an explicit
  /// pull-to-refresh / refresh button on My Tickets.
  void refreshUserTickets(String userId) {
    loadUserTickets(userId);
  }

  Future<void> clearTicketHistory(String userId) async {
    try {
      await _queueRepository.clearTicketHistory(userId);
      emit(state.copyWith(successMessage: 'History cleared'));
    } catch (_) {
      emit(state.copyWith(errorMessage: 'Could not clear history'));
    }
  }

  /// Re-syncs the waiting counter against the real ticket data. Safe to call
  /// silently on screen open and from a manual "refresh counts" action.
  Future<void> recalibrateWaitingCount(
    String queueId, {
    bool announce = false,
  }) async {
    try {
      await _queueRepository.recalibrateWaitingCount(queueId);
      if (announce) {
        emit(state.copyWith(successMessage: 'Waiting count refreshed'));
      }
    } catch (_) {
      if (announce) {
        emit(state.copyWith(errorMessage: 'Could not refresh waiting count'));
      }
    }
  }

  void clearMessages() {
    emit(state.copyWith(clearError: true, clearSuccess: true));
  }

  void clearQueueAlert() {
    emit(state.copyWith(clearQueueAlert: true));
  }

  void _syncActiveQueueWatchers() {
    final activeIds =
        state.activeTickets.map((t) => t.queueId).toSet();
    final staleIds = _activeQueueTicketWatchers.keys
        .where((id) => !activeIds.contains(id))
        .toList();
    for (final id in staleIds) {
      _activeQueueTicketWatchers.remove(id)?.cancel();
      _ticketsByQueueId.remove(id);
    }
    for (final queueId in activeIds) {
      if (_activeQueueTicketWatchers.containsKey(queueId)) continue;
      _activeQueueTicketWatchers[queueId] =
          _queueRepository.getQueueTickets(queueId).listen(
        (tickets) {
          _ticketsByQueueId[queueId] = tickets;
          _evaluateQueueNotifications();
        },
      );
    }
  }

  int? _peopleAhead(QueueTicket ticket) {
    final queueTickets = _ticketsByQueueId[ticket.queueId];
    if (queueTickets == null) return null;
    return queueTickets
        .where((t) =>
            t.status == TicketStatus.waiting &&
            t.ticketNumber < ticket.ticketNumber)
        .length;
  }

  Future<void> _evaluateQueueNotifications() async {
    String? alert = await _notifyEndedTickets();
    _syncRememberedStatuses();

    final active = state.activeTickets;
    if (active.isEmpty) {
      _notifiedAlmostIds.clear();
      _notifiedTurnIds.clear();
      _notificationsPrimed = true;
      if (alert != null && !isClosed) {
        emit(state.copyWith(queueAlertMessage: alert));
      }
      return;
    }

    for (final ticket in active) {
      if (ticket.status == TicketStatus.waiting &&
          !_ticketsByQueueId.containsKey(ticket.queueId)) {
        if (alert != null && !isClosed) {
          emit(state.copyWith(queueAlertMessage: alert));
        }
        return;
      }
    }

    if (!_notificationsPrimed) {
      for (final ticket in active) {
        if (ticket.status == TicketStatus.serving) {
          _notifiedTurnIds.add(ticket.id);
        } else if (ticket.status == TicketStatus.waiting) {
          final ahead = _peopleAhead(ticket);
          if (ahead != null &&
              ahead <= AppConstants.notifyWhenPositionReaches) {
            _notifiedAlmostIds.add(ticket.id);
          }
        }
      }
      _notificationsPrimed = true;
      return;
    }

    for (final ticket in active) {
      if (ticket.status == TicketStatus.serving) {
        if (_notifiedTurnIds.add(ticket.id)) {
          final body =
              "It's your turn at ${ticket.queueName}! Ticket #${ticket.ticketNumber}";
          alert = body;
          await _notifications.showQueueAlert(
            ticketId: ticket.id,
            title: 'Your turn',
            body: body,
            idSalt: 1,
          );
        }
        continue;
      }

      if (ticket.status != TicketStatus.waiting) continue;
      final ahead = _peopleAhead(ticket);
      if (ahead == null) continue;
      if (ahead > AppConstants.notifyWhenPositionReaches) continue;
      if (!_notifiedAlmostIds.add(ticket.id)) continue;

      final body = ahead == 0
          ? "You're next at ${ticket.queueName} (ticket #${ticket.ticketNumber})"
          : '$ahead ${ahead == 1 ? 'person' : 'people'} ahead at ${ticket.queueName}';
      alert = body;
      await _notifications.showQueueAlert(
        ticketId: ticket.id,
        title: 'Queue update',
        body: body,
      );
    }

    final activeIds = active.map((t) => t.id).toSet();
    _notifiedAlmostIds.removeWhere((id) => !activeIds.contains(id));
    _notifiedTurnIds.removeWhere((id) => !activeIds.contains(id));

    if (alert != null && !isClosed) {
      emit(state.copyWith(queueAlertMessage: alert));
    }
  }

  /// Served (confirmation), cancelled by the leader / queue close, or no-show.
  /// Skips a cancel the user started themselves.
  Future<String?> _notifyEndedTickets() async {
    String? alert;
    for (final ticket in state.userTickets) {
      final previous = _lastTicketStatus[ticket.id];
      if (previous == null || previous == ticket.status) continue;
      if (ticket.status == TicketStatus.cancelled) {
        if (_selfCancelledIds.contains(ticket.id)) continue;
        if (!_notifiedEndedIds.add(ticket.id)) continue;
        final body =
            'Your ticket at ${ticket.queueName} (#${ticket.ticketNumber}) was cancelled.';
        alert = body;
        await _notifications.showQueueAlert(
          ticketId: ticket.id,
          title: 'Ticket cancelled',
          body: body,
          idSalt: 2,
        );
      } else if (ticket.status == TicketStatus.noShow) {
        if (!_notifiedEndedIds.add(ticket.id)) continue;
        final body =
            'You were marked as no-show at ${ticket.queueName}. Join again if you still need service.';
        alert = body;
        await _notifications.showQueueAlert(
          ticketId: ticket.id,
          title: 'Marked as no-show',
          body: body,
          idSalt: 2,
        );
      } else if (ticket.status == TicketStatus.served) {
        if (!_notifiedEndedIds.add(ticket.id)) continue;
        final body =
            'You\'re all set at ${ticket.queueName} (ticket #${ticket.ticketNumber}).';
        alert = body;
        await _notifications.showQueueAlert(
          ticketId: ticket.id,
          title: 'Service complete',
          body: body,
          idSalt: 2,
        );
      }
    }
    return alert;
  }

  void _syncRememberedStatuses() {
    final ids = state.userTickets.map((t) => t.id).toSet();
    _lastTicketStatus.removeWhere((id, _) => !ids.contains(id));
    for (final ticket in state.userTickets) {
      _lastTicketStatus[ticket.id] = ticket.status;
    }
    _notifiedEndedIds.removeWhere((id) => !ids.contains(id));
    _selfCancelledIds.removeWhere((id) => !ids.contains(id));
  }

  @override
  Future<void> close() {
    _queuesSubscription?.cancel();
    _ticketsSubscription?.cancel();
    _ledQueuesSubscription?.cancel();
    _managedTicketsSubscription?.cancel();
    for (final sub in _activeQueueTicketWatchers.values) {
      sub.cancel();
    }
    _activeQueueTicketWatchers.clear();
    return super.close();
  }
}
