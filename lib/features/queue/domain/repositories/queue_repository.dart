import '../entities/service_queue.dart';
import '../entities/queue_ticket.dart';
import '../../../../core/enums/enums.dart';

abstract class QueueRepository {
  Stream<List<ServiceQueue>> getActiveQueues();
  Stream<List<ServiceQueue>> getQueuesByCategory(QueueCategory category);

  Stream<ServiceQueue> getQueueStream(String queueId);
  Future<ServiceQueue> getQueue(String queueId);
  Future<QueueTicket> joinQueue({
    required String queueId,
    required String userId,
    required String userName,
  });
  Future<void> cancelTicket(String ticketId);
  Stream<List<QueueTicket>> getUserTickets(String userId);
  Stream<QueueTicket> getTicketStream(String ticketId);
  Stream<List<QueueTicket>> getActiveUserTickets(String userId);

  /// Queues where the user is the creator (leader). Uses `adminId` in Firestore.
  Stream<List<ServiceQueue>> getLedQueues(String userId);

  Future<ServiceQueue> createQueue({
    required String name,
    required String description,
    required QueueCategory category,
    required String leaderId,
    required String leaderName,
    required int estimatedServiceTimeMinutes,
    int serviceCounters,
    String? location,
  });

  /// Updates how many parallel counters the queue runs (clamped to >= 1).
  Future<void> updateServiceCounters(String queueId, int counters);

  Future<void> updateQueue(ServiceQueue queue);
  Future<void> deleteQueue(String queueId);
  Future<void> callNext(String queueId);
  Future<void> completeServing(String queueId, String ticketId);
  Stream<List<QueueTicket>> getQueueTickets(String queueId);
  Future<void> toggleQueueActive(String queueId, bool isActive);
  Future<void> markNoShow(String queueId, String ticketId);

  /// Stops new joins and cancels all waiting tickets. Leader finishes anyone currently serving separately.
  Future<void> closeQueueForToday(String queueId);

  /// Leader returns someone in line before they are called (same as user self-cancel rules-wise).
  Future<void> leaderRemoveWaitingTicket(String ticketId);

  /// Re-syncs the queue's `cancelledWaitingCount` against the real number of
  /// `waiting` tickets sitting ahead of `currentServingNumber`. Fixes drift
  /// from old data created before the counter existed.
  Future<void> recalibrateWaitingCount(String queueId);

  /// Hard-deletes every non-active (served / cancelled / no-show) ticket the
  /// user owns. Active tickets (waiting / serving) are kept untouched.
  Future<void> clearTicketHistory(String userId);
}
