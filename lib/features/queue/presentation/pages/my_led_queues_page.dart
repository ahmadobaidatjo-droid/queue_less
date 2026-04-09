import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/service_queue.dart';
import '../cubit/queue_cubit.dart';
import '../cubit/queue_state.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import 'create_queue_page.dart';
import 'manage_queue_page.dart';

/// Queues the current user created (leader).
class MyLedQueuesPage extends StatefulWidget {
  const MyLedQueuesPage({super.key});

  @override
  State<MyLedQueuesPage> createState() => _MyLedQueuesPageState();
}

class _MyLedQueuesPageState extends State<MyLedQueuesPage> {
  Future<void> _refresh() async {
    final auth = context.read<AuthCubit>().state;
    if (auth is Authenticated) {
      context.read<QueueCubit>().loadLedQueues(auth.user.id);
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Queues'),
        titleTextStyle: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const CreateQueuePage()),
          );
          await _refresh();
        },
        icon: const Icon(Icons.add),
        label: const Text('New Queue'),
      ),
      body: BlocBuilder<QueueCubit, QueueState>(
        builder: (context, state) {
          if (state.ledQueuesError != null) {
            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Card(
                  color: theme.colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.error_outline,
                                color: theme.colorScheme.onErrorContainer),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                state.ledQueuesError!,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _refresh,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }

          if (state.isLedQueuesLoading && state.ledQueues.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state.ledQueues.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  SizedBox(
                    height: MediaQuery.sizeOf(context).height * 0.25,
                  ),
                  Icon(
                    Icons.how_to_reg_outlined,
                    size: 64,
                    color:
                        theme.colorScheme.onSurfaceVariant.withAlpha(128),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'You have not created any queues yet',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap + to create a queue—you will always see it here to run it for the day.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
              itemCount: state.ledQueues.length,
              itemBuilder: (context, index) {
                final queue = state.ledQueues[index];
                return _LedQueueCard(
                  queue: queue,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ManageQueuePage(queue: queue),
                      ),
                    );
                  },
                  onToggle: (isActive) {
                    context
                        .read<QueueCubit>()
                        .toggleQueueActive(queue.id, isActive);
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _LedQueueCard extends StatelessWidget {
  final ServiceQueue queue;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  const _LedQueueCard({
    required this.queue,
    required this.onTap,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: queue.category.color.withAlpha(25),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      queue.category.icon,
                      color: queue.category.color,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          queue.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              queue.category.displayName,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: queue.isActive
                                    ? Colors.green.withAlpha(28)
                                    : theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                queue.isActive
                                    ? 'Open — accepting joins'
                                    : 'Closed — no new joins',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: queue.isActive
                                      ? Colors.green.shade800
                                      : theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: queue.isActive,
                    onChanged: onToggle,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Tap to manage line & end for the day',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _Stat(
                    label: 'Serving',
                    value: queue.nowServingDisplay,
                  ),
                  _Stat(
                    label: 'Waiting',
                    value: '${queue.waitingCount}',
                  ),
                  _Stat(
                    label: 'Total issued',
                    value: '${queue.lastTicketNumber}',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
