import 'package:equatable/equatable.dart';
import '../../domain/entities/service_queue.dart';
import '../../domain/entities/queue_ticket.dart';
import '../../../../core/enums/enums.dart';

class QueueState extends Equatable {
  final List<ServiceQueue> queues;
  final List<ServiceQueue> ledQueues;
  final List<QueueTicket> userTickets;
  final List<QueueTicket> managedQueueTickets;
  final bool isLedQueuesLoading;
  final bool isCreatingQueue;
  final bool isLoading;
  final String? errorMessage;
  final String? ledQueuesError;
  final String? successMessage;
  final String? queueAlertMessage;
  final QueueCategory? selectedCategory;

  const QueueState({
    this.queues = const [],
    this.ledQueues = const [],
    this.userTickets = const [],
    this.managedQueueTickets = const [],
    this.isLedQueuesLoading = false,
    this.isCreatingQueue = false,
    this.isLoading = false,
    this.errorMessage,
    this.ledQueuesError,
    this.successMessage,
    this.queueAlertMessage,
    this.selectedCategory,
  });

  QueueState copyWith({
    List<ServiceQueue>? queues,
    List<ServiceQueue>? ledQueues,
    List<QueueTicket>? userTickets,
    List<QueueTicket>? managedQueueTickets,
    bool? isLedQueuesLoading,
    bool? isCreatingQueue,
    bool? isLoading,
    String? errorMessage,
    String? ledQueuesError,
    String? successMessage,
    String? queueAlertMessage,
    QueueCategory? selectedCategory,
    bool clearError = false,
    bool clearLedQueuesError = false,
    bool clearSuccess = false,
    bool clearQueueAlert = false,
    bool clearCategory = false,
    bool clearManagedTickets = false,
  }) {
    return QueueState(
      queues: queues ?? this.queues,
      ledQueues: ledQueues ?? this.ledQueues,
      userTickets: userTickets ?? this.userTickets,
      managedQueueTickets: clearManagedTickets
          ? const []
          : (managedQueueTickets ?? this.managedQueueTickets),
      isLedQueuesLoading: isLedQueuesLoading ?? this.isLedQueuesLoading,
      isCreatingQueue: isCreatingQueue ?? this.isCreatingQueue,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      ledQueuesError: clearLedQueuesError
          ? null
          : (ledQueuesError ?? this.ledQueuesError),
      successMessage:
          clearSuccess ? null : (successMessage ?? this.successMessage),
      queueAlertMessage: clearQueueAlert
          ? null
          : (queueAlertMessage ?? this.queueAlertMessage),
      selectedCategory:
          clearCategory ? null : (selectedCategory ?? this.selectedCategory),
    );
  }

  List<QueueTicket> get activeTickets =>
      userTickets.where((t) => t.isActive).toList();

  List<QueueTicket> get pastTickets =>
      userTickets.where((t) => !t.isActive).toList();

  @override
  List<Object?> get props => [
    queues,
    ledQueues,
    userTickets,
    managedQueueTickets,
    isLedQueuesLoading,
    isCreatingQueue,
    isLoading,
    errorMessage,
    ledQueuesError,
    successMessage,
    queueAlertMessage,
    selectedCategory,
  ];
}
