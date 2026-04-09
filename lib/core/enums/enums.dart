import 'package:flutter/material.dart';

enum QueueCategory {
  clinic,
  bank,
  university,
  government,
  other;

  String get displayName => switch (this) {
    QueueCategory.clinic => 'Clinic',
    QueueCategory.bank => 'Bank',
    QueueCategory.university => 'University',
    QueueCategory.government => 'Government',
    QueueCategory.other => 'Other',
  };

  IconData get icon => switch (this) {
    QueueCategory.clinic => Icons.local_hospital_outlined,
    QueueCategory.bank => Icons.account_balance_outlined,
    QueueCategory.university => Icons.school_outlined,
    QueueCategory.government => Icons.apartment_outlined,
    QueueCategory.other => Icons.category_outlined,
  };

  Color get color => switch (this) {
    QueueCategory.clinic => const Color(0xFFE53935),
    QueueCategory.bank => const Color(0xFF1E88E5),
    QueueCategory.university => const Color(0xFF43A047),
    QueueCategory.government => const Color(0xFFFB8C00),
    QueueCategory.other => const Color(0xFF8E24AA),
  };
}

enum TicketStatus {
  waiting,
  serving,
  served,
  cancelled,
  noShow;

  String get displayName => switch (this) {
    TicketStatus.waiting => 'Waiting',
    TicketStatus.serving => 'Now Serving',
    TicketStatus.served => 'Served',
    TicketStatus.cancelled => 'Cancelled',
    TicketStatus.noShow => 'No Show',
  };

  Color get color => switch (this) {
    TicketStatus.waiting => const Color(0xFFFFA726),
    TicketStatus.serving => const Color(0xFF66BB6A),
    TicketStatus.served => const Color(0xFF78909C),
    TicketStatus.cancelled => const Color(0xFFEF5350),
    TicketStatus.noShow => const Color(0xFFBDBDBD),
  };

  IconData get icon => switch (this) {
    TicketStatus.waiting => Icons.hourglass_top,
    TicketStatus.serving => Icons.notifications_active,
    TicketStatus.served => Icons.check_circle_outline,
    TicketStatus.cancelled => Icons.cancel_outlined,
    TicketStatus.noShow => Icons.person_off_outlined,
  };
}
