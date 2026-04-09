import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/queue_cubit.dart';
import '../cubit/queue_state.dart';
import '../widgets/queue_card.dart';
import '../../../../core/enums/enums.dart';
import 'queue_detail_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('QueueLess'),
        titleTextStyle: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.primary,
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              'Browse Queues',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const _CategoryFilter(),
          const SizedBox(height: 8),
          Expanded(
            child: BlocBuilder<QueueCubit, QueueState>(
              builder: (context, state) {
                if (state.isLoading && state.queues.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (state.queues.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.queue,
                          size: 64,
                          color: theme.colorScheme.onSurfaceVariant
                              .withAlpha(128),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No queues available',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Check back later for available queues',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    context.read<QueueCubit>().loadQueues();
                    await Future.delayed(
                        const Duration(milliseconds: 500));
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: state.queues.length,
                    itemBuilder: (context, index) {
                      final queue = state.queues[index];
                      return QueueCard(
                        queue: queue,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => QueueDetailPage(
                                queueId: queue.id,
                                initialQueue: queue,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryFilter extends StatelessWidget {
  const _CategoryFilter();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<QueueCubit, QueueState>(
      buildWhen: (prev, curr) =>
          prev.selectedCategory != curr.selectedCategory,
      builder: (context, state) {
        return SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FilterChip(
                  label: const Text('All'),
                  selected: state.selectedCategory == null,
                  onSelected: (_) {
                    context.read<QueueCubit>().filterByCategory(null);
                  },
                ),
              ),
              ...QueueCategory.values.map(
                (category) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilterChip(
                    avatar: Icon(category.icon, size: 18),
                    label: Text(category.displayName),
                    selected: state.selectedCategory == category,
                    onSelected: (_) {
                      context.read<QueueCubit>().filterByCategory(
                            state.selectedCategory == category
                                ? null
                                : category,
                          );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
