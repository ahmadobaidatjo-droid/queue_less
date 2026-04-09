import 'package:equatable/equatable.dart';
import '../../../../core/enums/enums.dart';

class QueueTicket extends Equatable {
  final String id;
  final String queueId;
  final String queueName;
  final String userId;
  final String userName;
  final int ticketNumber;
  final TicketStatus status;
  final DateTime joinedAt;
  final DateTime? calledAt;
  final DateTime? servedAt;

  const QueueTicket({
    required this.id,
    required this.queueId,
    required this.queueName,
    required this.userId,
    required this.userName,
    required this.ticketNumber,
    required this.status,
    required this.joinedAt,
    this.calledAt,
    this.servedAt,
  });

  /// How many tickets are still ahead of this one (0 = you are next or being served).
  int peopleAheadOfYou(int queueCurrentServingNumber) {
    if (status == TicketStatus.serving) return 0;
    final ahead = ticketNumber - queueCurrentServingNumber - 1;
    return ahead < 0 ? 0 : ahead;
  }

  bool get isActive =>
      status == TicketStatus.waiting || status == TicketStatus.serving;

  QueueTicket copyWith({
    String? id,
    String? queueId,
    String? queueName,
    String? userId,
    String? userName,
    int? ticketNumber,
    TicketStatus? status,
    DateTime? joinedAt,
    DateTime? calledAt,
    DateTime? servedAt,
  }) {
    return QueueTicket(
      id: id ?? this.id,
      queueId: queueId ?? this.queueId,
      queueName: queueName ?? this.queueName,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      ticketNumber: ticketNumber ?? this.ticketNumber,
      status: status ?? this.status,
      joinedAt: joinedAt ?? this.joinedAt,
      calledAt: calledAt ?? this.calledAt,
      servedAt: servedAt ?? this.servedAt,
    );
  }

  @override
  List<Object?> get props => [
    id, queueId, queueName, userId, userName,
    ticketNumber, status, joinedAt, calledAt, servedAt,
  ];
}
