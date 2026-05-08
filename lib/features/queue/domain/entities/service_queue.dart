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
  /// Leader-provided fallback used until at least one ticket has been served.
  final int estimatedServiceTimeMinutes;
  /// Rolling average of actual `servedAt - calledAt` over completed tickets, in seconds.
  final double averageServiceTimeSeconds;
  /// Number of completed tickets that contributed to [averageServiceTimeSeconds].
  final int servedTicketsCount;
  /// Tickets that were cancelled (by the user or the leader) while still
  /// waiting in line — i.e. they were issued but never reached the counter.
  /// Used to keep [waitingCount] accurate without re-querying tickets.
  final int cancelledWaitingCount;
  /// Tickets currently in `serving` status — customers who were called
  /// next but have not yet been marked complete or no-show.
  final int currentlyServingCount;
  /// How many parallel service counters / staff this queue runs (1 by default).
  /// Leader can call next as many times as this without auto-completing,
  /// useful for clinics with multiple doctors or banks with multiple tellers.
  final int serviceCounters;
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
    this.averageServiceTimeSeconds = 0,
    this.servedTicketsCount = 0,
    this.cancelledWaitingCount = 0,
    this.currentlyServingCount = 0,
    this.serviceCounters = 1,
    this.location,
    required this.createdAt,
  });

  bool isLedBy(String userId) => leaderId == userId;

  int get waitingCount {
    final count =
        lastTicketNumber - currentServingNumber - cancelledWaitingCount;
    return count < 0 ? 0 : count;
  }

  /// Always at least 1 — used as the divisor in wait-time math, so guarding
  /// here protects against accidentally-zero counter configs.
  int get effectiveCounters => serviceCounters > 0 ? serviceCounters : 1;

  /// `true` when every counter is currently occupied with a serving ticket.
  bool get isAtCapacity => currentlyServingCount >= effectiveCounters;

  /// True once the queue has measured at least one real service duration.
  bool get hasMeasuredServiceTime => servedTicketsCount > 0;

  /// Best available per-person service time (in seconds): the measured rolling
  /// average if any tickets have been served, otherwise the leader-provided
  /// estimate.
  double get effectiveServiceSeconds => hasMeasuredServiceTime
      ? averageServiceTimeSeconds
      : estimatedServiceTimeMinutes * 60.0;

  /// Same as [effectiveServiceSeconds] but expressed in minutes (not rounded).
  double get effectiveServiceMinutes => effectiveServiceSeconds / 60.0;

  /// Estimated wait (minutes) for someone joining the queue right now.
  /// Divides by the number of parallel counters so multi-counter queues
  /// drain faster.
  int get estimatedWaitMinutes => (waitingCount *
          effectiveServiceSeconds /
          effectiveCounters /
          60)
      .round();

  /// Estimated wait (minutes) given a precomputed people-ahead count.
  /// Use this when the caller knows the real ahead count (e.g. by listening
  /// to the queue's tickets stream and counting waiting tickets with a lower
  /// ticket number than the current one). Result is divided by the number
  /// of service counters running in parallel.
  int estimatedWaitMinutesWithAhead(int ahead) {
    final clamped = ahead < 0 ? 0 : ahead;
    final services = currentServingNumber > 0 ? clamped + 1 : clamped;
    if (services <= 0) return 0;
    return (services * effectiveServiceSeconds / effectiveCounters / 60)
        .round();
  }

  /// Human-readable form of [minutes]. Returns `<1m` when the rounded value is
  /// zero but a wait still exists, and `Xh Ym` past the hour mark.
  static String formatMinutes(int minutes, {bool hasWait = true}) {
    if (minutes <= 0) return hasWait ? '<1m' : '0m';
    if (minutes >= 60) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      return m == 0 ? '${h}h' : '${h}h ${m}m';
    }
    return '${minutes}m';
  }

  String get formattedEstimatedWait =>
      formatMinutes(estimatedWaitMinutes, hasWait: waitingCount > 0);

  String formattedWaitWithAhead(int ahead) {
    final clamped = ahead < 0 ? 0 : ahead;
    final minutes = estimatedWaitMinutesWithAhead(clamped);
    final hasWait = clamped > 0 || currentServingNumber > 0;
    return formatMinutes(minutes, hasWait: hasWait);
  }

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
    double? averageServiceTimeSeconds,
    int? servedTicketsCount,
    int? cancelledWaitingCount,
    int? currentlyServingCount,
    int? serviceCounters,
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
      averageServiceTimeSeconds:
          averageServiceTimeSeconds ?? this.averageServiceTimeSeconds,
      servedTicketsCount: servedTicketsCount ?? this.servedTicketsCount,
      cancelledWaitingCount:
          cancelledWaitingCount ?? this.cancelledWaitingCount,
      currentlyServingCount:
          currentlyServingCount ?? this.currentlyServingCount,
      serviceCounters: serviceCounters ?? this.serviceCounters,
      location: location ?? this.location,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props => [
    id, name, description, category, leaderId, leaderName,
    isActive, lastTicketNumber, currentServingNumber,
    estimatedServiceTimeMinutes, averageServiceTimeSeconds,
    servedTicketsCount, cancelledWaitingCount,
    currentlyServingCount, serviceCounters, location, createdAt,
  ];
}
