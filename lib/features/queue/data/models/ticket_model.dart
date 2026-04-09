import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/queue_ticket.dart';
import '../../../../core/enums/enums.dart';

class TicketModel extends QueueTicket {
  const TicketModel({
    required super.id,
    required super.queueId,
    required super.queueName,
    required super.userId,
    required super.userName,
    required super.ticketNumber,
    required super.status,
    required super.joinedAt,
    super.calledAt,
    super.servedAt,
  });

  factory TicketModel.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TicketModel(
      id: doc.id,
      queueId: data['queueId'] ?? '',
      queueName: data['queueName'] ?? '',
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? '',
      ticketNumber: data['ticketNumber'] ?? 0,
      status: TicketStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => TicketStatus.waiting,
      ),
      joinedAt: (data['joinedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      calledAt: (data['calledAt'] as Timestamp?)?.toDate(),
      servedAt: (data['servedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'queueId': queueId,
      'queueName': queueName,
      'userId': userId,
      'userName': userName,
      'ticketNumber': ticketNumber,
      'status': status.name,
      'joinedAt': Timestamp.fromDate(joinedAt),
      if (calledAt != null) 'calledAt': Timestamp.fromDate(calledAt!),
      if (servedAt != null) 'servedAt': Timestamp.fromDate(servedAt!),
    };
  }
}
