import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/service_queue.dart';
import '../../domain/entities/queue_ticket.dart';
import '../../data/models/queue_model.dart';
import '../cubit/queue_cubit.dart';
import '../cubit/queue_state.dart';
import '../../../../core/enums/enums.dart';

class ManageQueuePage extends StatefulWidget {
  final ServiceQueue queue;

  const ManageQueuePage({super.key, required this.queue});

  @override
  State<ManageQueuePage> createState() => _ManageQueuePageState();
}

class _ManageQueuePageState extends State<ManageQueuePage>
    with SingleTickerProviderStateMixin {
  late final QueueCubit _queueCubit;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _queueCubit = context.read<QueueCubit>();
    _queueCubit.loadManagedQueueTickets(widget.queue.id);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _queueCubit.clearManagedTickets();
    super.dispose();
  }

  void _confirmEndForToday(BuildContext context, String queueId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End queue for today?'),
        content: const Text(
          'This will stop new people from joining, cancel everyone still waiting in line, '
          'and mark the queue as closed. If someone is currently being served, you can still '
          'complete or mark no-show on the Live tab.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              context.read<QueueCubit>().closeQueueForToday(queueId);
              Navigator.pop(ctx);
            },
            child: const Text('End for today'),
          ),
        ],
      ),
    );
  }

  void _confirmRemoveWaiting(
    BuildContext context,
    QueueTicket ticket,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove from queue'),
        content: Text('Remove ${ticket.userName} (#${ticket.ticketNumber}) from the line?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              context.read<QueueCubit>().leaderRemoveWaitingTicket(ticket.id);
              Navigator.pop(ctx);
            },
            child: Text(
              'Remove',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocListener<QueueCubit, QueueState>(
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
          title: Text(widget.queue.name),
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(text: 'Live'),
              Tab(text: 'History'),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmDelete(context),
            ),
          ],
        ),
        body: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('queues')
              .doc(widget.queue.id)
              .snapshots(),
          builder: (context, queueSnapshot) {
            final currentQueue =
                queueSnapshot.hasData && queueSnapshot.data!.exists
                    ? QueueModel.fromDocument(queueSnapshot.data!)
                    : widget.queue;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!currentQueue.isActive)
                  Material(
                    color: theme.colorScheme.errorContainer.withAlpha(200),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.lock_outline,
                              color: theme.colorScheme.onErrorContainer),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Closed — not accepting new joins.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onErrorContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Accepting joins',
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      Switch.adaptive(
                        value: currentQueue.isActive,
                        onChanged: (v) => context
                            .read<QueueCubit>()
                            .toggleQueueActive(currentQueue.id, v),
                      ),
                    ],
                  ),
                ),
                _QueueStatusBar(queue: currentQueue),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: currentQueue.waitingCount > 0
                              ? () => context
                                  .read<QueueCubit>()
                                  .callNext(widget.queue.id)
                              : null,
                          icon: const Icon(Icons.skip_next),
                          label: const Text('Call next'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              _confirmEndForToday(context, currentQueue.id),
                          icon: const Icon(Icons.event_busy),
                          label: const Text('End today'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _LiveTab(
                        queueId: widget.queue.id,
                        onRemoveWaiting: (t) =>
                            _confirmRemoveWaiting(context, t),
                      ),
                      _HistoryTab(),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete queue permanently'),
        content: const Text(
          'This removes the queue and cancels waiting tickets. Use “End today” if you only want to stop for the day.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              context.read<QueueCubit>().deleteQueue(widget.queue.id);
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: Text(
              'Delete',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveTab extends StatelessWidget {
  final String queueId;
  final void Function(QueueTicket) onRemoveWaiting;

  const _LiveTab({
    required this.queueId,
    required this.onRemoveWaiting,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<QueueCubit, QueueState>(
      buildWhen: (p, c) => p.managedQueueTickets != c.managedQueueTickets,
      builder: (context, state) {
        final tickets = state.managedQueueTickets;
        final live = tickets
            .where((t) =>
                t.status == TicketStatus.waiting ||
                t.status == TicketStatus.serving)
            .toList()
          ..sort((a, b) => a.ticketNumber.compareTo(b.ticketNumber));

        if (live.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.inbox_outlined,
                    size: 48,
                    color:
                        theme.colorScheme.onSurfaceVariant.withAlpha(128),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No one in line',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: live.length,
          itemBuilder: (context, index) {
            final ticket = live[index];
            return _TicketManageCard(
              ticket: ticket,
              queueId: queueId,
              onRemoveWaiting: ticket.status == TicketStatus.waiting
                  ? () => onRemoveWaiting(ticket)
                  : null,
            );
          },
        );
      },
    );
  }
}

class _HistoryTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<QueueCubit, QueueState>(
      buildWhen: (p, c) => p.managedQueueTickets != c.managedQueueTickets,
      builder: (context, state) {
        final tickets = state.managedQueueTickets;
        final done = tickets
            .where((t) =>
                t.status != TicketStatus.waiting &&
                t.status != TicketStatus.serving)
            .toList()
          ..sort((a, b) => b.joinedAt.compareTo(a.joinedAt));

        if (done.isEmpty) {
          return Center(
            child: Text(
              'No completed or removed tickets yet',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: done.length,
          itemBuilder: (context, index) {
            final t = done[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(
                    '#${t.ticketNumber}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                title: Text(t.userName),
                subtitle: Text(t.status.displayName),
                trailing: Icon(t.status.icon, color: t.status.color, size: 22),
              ),
            );
          },
        );
      },
    );
  }
}

class _QueueStatusBar extends StatelessWidget {
  final ServiceQueue queue;
  const _QueueStatusBar({required this.queue});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            theme.colorScheme.primary,
            theme.colorScheme.primary.withAlpha(204),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatusItem(
            label: 'Now serving',
            value: queue.nowServingDisplay,
            icon: Icons.person,
          ),
          Container(
            width: 1,
            height: 36,
            color: Colors.white.withAlpha(77),
          ),
          _StatusItem(
            label: 'Waiting',
            value: '${queue.waitingCount}',
            icon: Icons.people,
          ),
        ],
      ),
    );
  }
}

class _StatusItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _StatusItem({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withAlpha(204),
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

class _TicketManageCard extends StatelessWidget {
  final QueueTicket ticket;
  final String queueId;
  final VoidCallback? onRemoveWaiting;

  const _TicketManageCard({
    required this.ticket,
    required this.queueId,
    this.onRemoveWaiting,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isServing = ticket.status == TicketStatus.serving;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: isServing ? Colors.green.withAlpha(13) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isServing
              ? Colors.green.withAlpha(77)
              : theme.colorScheme.outlineVariant.withAlpha(128),
        ),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isServing
              ? Colors.green.withAlpha(25)
              : theme.colorScheme.primaryContainer,
          child: Text(
            '#${ticket.ticketNumber}',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: isServing
                  ? Colors.green
                  : theme.colorScheme.onPrimaryContainer,
            ),
          ),
        ),
        title: Text(
          ticket.userName,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          isServing ? 'Serving — complete or no-show' : 'Waiting in line',
          style: TextStyle(
            color: isServing
                ? Colors.green
                : theme.colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        trailing: isServing
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.check_circle, color: Colors.green),
                    tooltip: 'Done',
                    onPressed: () {
                      context
                          .read<QueueCubit>()
                          .completeServing(queueId, ticket.id);
                    },
                  ),
                  IconButton(
                    icon:
                        Icon(Icons.person_off, color: theme.colorScheme.error),
                    tooltip: 'No show',
                    onPressed: () {
                      context.read<QueueCubit>().markNoShow(queueId, ticket.id);
                    },
                  ),
                ],
              )
            : IconButton(
                icon: Icon(Icons.person_remove_outlined,
                    color: theme.colorScheme.error),
                tooltip: 'Remove from line',
                onPressed: onRemoveWaiting,
              ),
      ),
    );
  }
}
