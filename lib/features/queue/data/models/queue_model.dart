import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/service_queue.dart';
import '../../../../core/enums/enums.dart';

class QueueModel extends ServiceQueue {
  const QueueModel({
    required super.id,
    required super.name,
    required super.description,
    required super.category,
    required super.leaderId,
    required super.leaderName,
    required super.isActive,
    required super.lastTicketNumber,
    required super.currentServingNumber,
    required super.estimatedServiceTimeMinutes,
    super.averageServiceTimeSeconds,
    super.servedTicketsCount,
    super.cancelledWaitingCount,
    super.currentlyServingCount,
    super.serviceCounters,
    super.location,
    required super.createdAt,
  });

  factory QueueModel.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final leaderId = '${data['leaderId'] ?? data['adminId'] ?? ''}';
    final leaderName = '${data['leaderName'] ?? data['adminName'] ?? ''}';
    return QueueModel(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      category: QueueCategory.values.firstWhere(
        (e) => e.name == data['category'],
        orElse: () => QueueCategory.other,
      ),
      leaderId: leaderId,
      leaderName: leaderName,
      isActive: data['isActive'] ?? false,
      lastTicketNumber: data['lastTicketNumber'] ?? 0,
      currentServingNumber: data['currentServingNumber'] ?? 0,
      estimatedServiceTimeMinutes: data['estimatedServiceTimeMinutes'] ?? 5,
      averageServiceTimeSeconds:
          (data['averageServiceTimeSeconds'] as num?)?.toDouble() ?? 0.0,
      servedTicketsCount: (data['servedTicketsCount'] as num?)?.toInt() ?? 0,
      cancelledWaitingCount:
          (data['cancelledWaitingCount'] as num?)?.toInt() ?? 0,
      currentlyServingCount:
          (data['currentlyServingCount'] as num?)?.toInt() ?? 0,
      serviceCounters:
          (data['serviceCounters'] as num?)?.toInt() ?? 1,
      location: data['location'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  factory QueueModel.fromEntity(ServiceQueue queue) {
    return QueueModel(
      id: queue.id,
      name: queue.name,
      description: queue.description,
      category: queue.category,
      leaderId: queue.leaderId,
      leaderName: queue.leaderName,
      isActive: queue.isActive,
      lastTicketNumber: queue.lastTicketNumber,
      currentServingNumber: queue.currentServingNumber,
      estimatedServiceTimeMinutes: queue.estimatedServiceTimeMinutes,
      averageServiceTimeSeconds: queue.averageServiceTimeSeconds,
      servedTicketsCount: queue.servedTicketsCount,
      cancelledWaitingCount: queue.cancelledWaitingCount,
      currentlyServingCount: queue.currentlyServingCount,
      serviceCounters: queue.serviceCounters,
      location: queue.location,
      createdAt: queue.createdAt,
    );
  }

  /// Keeps `adminId` / `adminName` for existing indexes and rules.
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'category': category.name,
      'leaderId': leaderId,
      'leaderName': leaderName,
      'adminId': leaderId,
      'adminName': leaderName,
      'isActive': isActive,
      'lastTicketNumber': lastTicketNumber,
      'currentServingNumber': currentServingNumber,
      'estimatedServiceTimeMinutes': estimatedServiceTimeMinutes,
      'averageServiceTimeSeconds': averageServiceTimeSeconds,
      'servedTicketsCount': servedTicketsCount,
      'cancelledWaitingCount': cancelledWaitingCount,
      'currentlyServingCount': currentlyServingCount,
      'serviceCounters': serviceCounters,
      'location': location,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
