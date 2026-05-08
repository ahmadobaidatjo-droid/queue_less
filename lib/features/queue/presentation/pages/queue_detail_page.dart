import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/service_queue.dart';
import '../../data/models/queue_model.dart';
import '../cubit/queue_cubit.dart';
import '../cubit/queue_state.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';

class QueueDetailPage extends StatelessWidget {
  final String queueId;
  /// Snapshot from the list; avoids a false "not found" before the server document is confirmed.
  final ServiceQueue? initialQueue;

  const QueueDetailPage({
    super.key,
    required this.queueId,
    this.initialQueue,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Queue Details')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('queues')
            .doc(queueId)
            .snapshots(includeMetadataChanges: true),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load this queue.\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data == null) {
            return const Center(child: CircularProgressIndicator());
          }

          final doc = snapshot.data!;

          // Cache can briefly report exists:false before server confirms (see FlutterFire #10331).
          late final ServiceQueue queue;
          if (doc.exists) {
            queue = QueueModel.fromDocument(doc);
          } else if (doc.metadata.isFromCache &&
              initialQueue != null &&
              initialQueue!.id == queueId) {
            queue = initialQueue!;
          } else if (!doc.metadata.isFromCache) {
            return const Center(child: Text('Queue not found'));
          } else {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            );
          }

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
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _QueueHeader(queue: queue),
                  const SizedBox(height: 24),
                  _QueueStats(queue: queue),
                  const SizedBox(height: 12),
                  _WaitTimeBreakdown(queue: queue),
                  const SizedBox(height: 24),
                  if (queue.description.isNotEmpty) ...[
                    Text(
                      'Description',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      queue.description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  if (queue.location != null &&
                      queue.location!.isNotEmpty) ...[
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          queue.location!,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                  _JoinButton(queue: queue),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _QueueHeader extends StatelessWidget {
  final ServiceQueue queue;
  const _QueueHeader({required this.queue});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categoryColor = queue.category.color;

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: categoryColor.withAlpha(25),
            borderRadius: BorderRadius.circular(16),
          ),
          child:
              Icon(queue.category.icon, color: categoryColor, size: 32),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                queue.name,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${queue.category.displayName} • ${queue.leaderName}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QueueStats extends StatelessWidget {
  final ServiceQueue queue;
  const _QueueStats({required this.queue});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            icon: Icons.confirmation_number_outlined,
            label: 'Now Serving',
            value: queue.nowServingDisplay,
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            icon: Icons.people_outlined,
            label: 'Waiting',
            value: '${queue.waitingCount}',
            color: const Color(0xFFFFA726),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            icon: Icons.timer_outlined,
            label: 'Est. Wait',
            value: queue.formattedEstimatedWait,
            color: const Color(0xFF66BB6A),
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withAlpha(51)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Subtle banner under the stat row that explains how the wait estimate was
/// computed: live average if measured, otherwise the leader's fallback.
class _WaitTimeBreakdown extends StatelessWidget {
  final ServiceQueue queue;
  const _WaitTimeBreakdown({required this.queue});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final perPersonMinutes = queue.effectiveServiceMinutes;
    final perPersonText = perPersonMinutes >= 1
        ? '~${perPersonMinutes.toStringAsFixed(perPersonMinutes >= 10 ? 0 : 1)} min'
        : '<1 min';

    final detailLine = queue.hasMeasuredServiceTime
        ? 'Live average: $perPersonText per person · '
            '${queue.servedTicketsCount} served'
        : 'Leader estimate: $perPersonText per person · awaiting first service';

    final headlineLine = queue.waitingCount == 0
        ? 'No one is waiting right now'
        : '${queue.waitingCount} ${queue.waitingCount == 1 ? "person" : "people"} ahead · '
            '~${queue.formattedEstimatedWait} total wait';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withAlpha(110),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withAlpha(120),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            queue.hasMeasuredServiceTime
                ? Icons.insights_outlined
                : Icons.info_outline,
            size: 18,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headlineLine,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detailLine,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _JoinButton extends StatelessWidget {
  final ServiceQueue queue;
  const _JoinButton({required this.queue});

  @override
  Widget build(BuildContext context) {
    if (!queue.isActive) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          'This queue is currently closed',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onErrorContainer,
          ),
        ),
      );
    }

    return BlocBuilder<QueueCubit, QueueState>(
      builder: (context, state) {
        final authState = context.read<AuthCubit>().state;
        if (authState is! Authenticated) return const SizedBox.shrink();

        final user = authState.user;
        final hasActiveTicket = state.userTickets.any(
          (t) => t.queueId == queue.id && t.isActive,
        );

        if (hasActiveTicket) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.check_circle,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 8),
                Text(
                  'You are already in this queue',
                  style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        }

        return ElevatedButton.icon(
          onPressed: state.isLoading
              ? null
              : () {
                  context.read<QueueCubit>().joinQueue(
                    queueId: queue.id,
                    userId: user.id,
                    userName: user.name,
                  );
                },
          icon: state.isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add_circle_outline),
          label: Text(state.isLoading ? 'Joining...' : 'Join Queue'),
        );
      },
    );
  }
}
