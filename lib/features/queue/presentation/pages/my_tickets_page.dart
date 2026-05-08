import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../cubit/queue_cubit.dart';
import '../cubit/queue_state.dart';
import '../../domain/entities/queue_ticket.dart';
import '../../data/models/queue_model.dart';
import '../../data/models/ticket_model.dart';
import '../../../../core/enums/enums.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';

class MyTicketsPage extends StatelessWidget {
  const MyTicketsPage({super.key});

  String? _currentUserId(BuildContext context) {
    final auth = context.read<AuthCubit>().state;
    return auth is Authenticated ? auth.user.id : null;
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final userId = _currentUserId(context);
    if (userId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear ticket history?'),
        content: const Text(
          'Are you sure you want to clear your ticket history? '
          'This permanently deletes all served, cancelled, and no-show '
          'tickets from your account. Active tickets are not affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear history'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context.read<QueueCubit>().clearTicketHistory(userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocListener<QueueCubit, QueueState>(
      listenWhen: (p, c) =>
          p.successMessage != c.successMessage ||
          p.errorMessage != c.errorMessage,
      listener: (context, state) {
        if (state.successMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.successMessage!)),
          );
          context.read<QueueCubit>().clearMessages();
        }
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: theme.colorScheme.error,
            ),
          );
          context.read<QueueCubit>().clearMessages();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Tickets'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh),
              onPressed: () {
                final id = _currentUserId(context);
                if (id != null) {
                  context.read<QueueCubit>().refreshUserTickets(id);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Refreshing tickets…')),
                  );
                }
              },
            ),
            BlocBuilder<QueueCubit, QueueState>(
              buildWhen: (p, c) => p.userTickets != c.userTickets,
              builder: (context, state) {
                final canClear = state.pastTickets.isNotEmpty;
                return IconButton(
                  tooltip: 'Clear history',
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed:
                      canClear ? () => _confirmClearHistory(context) : null,
                );
              },
            ),
          ],
        ),
        body: BlocBuilder<QueueCubit, QueueState>(
          builder: (context, state) {
            if (state.userTickets.isEmpty) {
              return RefreshIndicator(
                onRefresh: () async {
                  final id = _currentUserId(context);
                  if (id != null) {
                    context.read<QueueCubit>().refreshUserTickets(id);
                  }
                  await Future<void>.delayed(
                      const Duration(milliseconds: 500));
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: MediaQuery.sizeOf(context).height * 0.25,
                    ),
                    Icon(
                      Icons.confirmation_number_outlined,
                      size: 64,
                      color:
                          theme.colorScheme.onSurfaceVariant.withAlpha(128),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No tickets yet',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Join a queue to get started',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              );
            }

            final activeTickets = state.activeTickets;
            final pastTickets = state.pastTickets;

            return RefreshIndicator(
              onRefresh: () async {
                final id = _currentUserId(context);
                if (id != null) {
                  context.read<QueueCubit>().refreshUserTickets(id);
                }
                await Future<void>.delayed(
                    const Duration(milliseconds: 500));
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (activeTickets.isNotEmpty) ...[
                    Text(
                      'Active Tickets',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...activeTickets.map((ticket) => _TicketCard(
                          ticket: ticket,
                          isActive: true,
                          onCancel: () {
                            context
                                .read<QueueCubit>()
                                .cancelTicket(ticket.id);
                          },
                        )),
                    const SizedBox(height: 24),
                  ],
                  if (pastTickets.isNotEmpty) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Past Tickets',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _confirmClearHistory(context),
                          icon: const Icon(Icons.delete_sweep_outlined,
                              size: 18),
                          label: const Text('Clear history'),
                          style: TextButton.styleFrom(
                            foregroundColor: theme.colorScheme.error,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...pastTickets.map((ticket) => _TicketCard(
                          ticket: ticket,
                          isActive: false,
                        )),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  final QueueTicket ticket;
  final bool isActive;
  final VoidCallback? onCancel;

  const _TicketCard({
    required this.ticket,
    required this.isActive,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = ticket.status.color;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(25),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(ticket.status.icon,
                      color: statusColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ticket.queueName,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Ticket #${ticket.ticketNumber}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    ticket.status.displayName,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (isActive && ticket.status == TicketStatus.waiting) ...[
              const SizedBox(height: 12),
              StreamBuilder<DocumentSnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('queues')
                    .doc(ticket.queueId)
                    .snapshots(),
                builder: (context, queueSnap) {
                  if (!queueSnap.hasData || !queueSnap.data!.exists) {
                    return const SizedBox.shrink();
                  }
                  final queue = QueueModel.fromDocument(queueSnap.data!);

                  return StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('tickets')
                        .where('queueId', isEqualTo: ticket.queueId)
                        .snapshots(),
                    builder: (context, ticketsSnap) {
                      // While the tickets list loads, fall back to a
                      // safe rough estimate based on the queue counters.
                      final waitingTickets = ticketsSnap.hasData
                          ? ticketsSnap.data!.docs
                              .map(TicketModel.fromDocument)
                              .where((t) =>
                                  t.status == TicketStatus.waiting)
                              .toList()
                          : const <TicketModel>[];

                      // True position: number of waiting tickets with a
                      // strictly lower ticket number than this one.
                      final ahead = ticketsSnap.hasData
                          ? waitingTickets
                              .where((t) =>
                                  t.ticketNumber < ticket.ticketNumber)
                              .length
                          : (queue.waitingCount - 1).clamp(0, 1 << 31);

                      final waitText = queue.formattedWaitWithAhead(ahead);
                      final perPerson = queue.effectiveServiceMinutes;
                      final perPersonText = perPerson >= 1
                          ? '~${perPerson.toStringAsFixed(perPerson >= 10 ? 0 : 1)} min'
                          : '<1 min';
                      final basis = queue.hasMeasuredServiceTime
                          ? 'live avg'
                          : 'leader estimate';

                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer
                              .withAlpha(128),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              ahead == 0
                                  ? "You're next in line"
                                  : ahead <= 3
                                      ? 'Almost there! $ahead ahead of you'
                                      : '$ahead people ahead of you',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: ahead == 0
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme
                                        .onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.timer_outlined,
                                  size: 14,
                                  color: theme.colorScheme
                                      .onPrimaryContainer,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Estimated wait: $waitText',
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme
                                        .onPrimaryContainer,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$perPersonText per person · $basis',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme
                                    .onPrimaryContainer
                                    .withAlpha(180),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onCancel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                    side: BorderSide(color: theme.colorScheme.error),
                  ),
                  child: const Text('Cancel Ticket'),
                ),
              ),
            ],
            if (ticket.status == TicketStatus.serving) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.withAlpha(25),
                  borderRadius: BorderRadius.circular(10),
                  border:
                      Border.all(color: Colors.green.withAlpha(77)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.notifications_active,
                        color: Colors.green, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      "It's your turn! Please proceed.",
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
