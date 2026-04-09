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
    String? location,
  });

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
}
