import 'package:equatable/equatable.dart';
import '../../../../core/enums/enums.dart';

/// A service queue. [leaderId] / [leaderName] are stored in Firestore as `adminId` / `adminName`.
class ServiceQueue extends Equatable {
  final String id;
  final String name;
  final String description;
  final QueueCategory category;
  /// Same as document field `adminId` (queue creator = leader).
  final String leaderId;
  /// Same as document field `adminName`.
  final String leaderName;
  final bool isActive;
  final int lastTicketNumber;
  final int currentServingNumber;
  final int estimatedServiceTimeMinutes;
  final String? location;
  final DateTime createdAt;

  const ServiceQueue({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.leaderId,
    required this.leaderName,
    required this.isActive,
    required this.lastTicketNumber,
    required this.currentServingNumber,
    required this.estimatedServiceTimeMinutes,
    this.location,
    required this.createdAt,
  });

  bool isLedBy(String userId) => leaderId == userId;

  int get waitingCount {
    final count = lastTicketNumber - currentServingNumber;
    return count < 0 ? 0 : count;
  }

  int get estimatedWaitMinutes => waitingCount * estimatedServiceTimeMinutes;

  /// Shown when nobody has been called to the counter yet ([currentServingNumber] is 0).
  String get nowServingDisplay =>
      currentServingNumber <= 0 ? '—' : '#$currentServingNumber';

  ServiceQueue copyWith({
    String? id,
    String? name,
    String? description,
    QueueCategory? category,
    String? leaderId,
    String? leaderName,
    bool? isActive,
    int? lastTicketNumber,
    int? currentServingNumber,
    int? estimatedServiceTimeMinutes,
    String? location,
    DateTime? createdAt,
  }) {
    return ServiceQueue(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      leaderId: leaderId ?? this.leaderId,
      leaderName: leaderName ?? this.leaderName,
      isActive: isActive ?? this.isActive,
      lastTicketNumber: lastTicketNumber ?? this.lastTicketNumber,
      currentServingNumber:
          currentServingNumber ?? this.currentServingNumber,
      estimatedServiceTimeMinutes:
          estimatedServiceTimeMinutes ?? this.estimatedServiceTimeMinutes,
      location: location ?? this.location,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props => [
    id, name, description, category, leaderId, leaderName,
    isActive, lastTicketNumber, currentServingNumber,
    estimatedServiceTimeMinutes, location, createdAt,
  ];
}
