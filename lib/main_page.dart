import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'features/auth/presentation/cubit/auth_cubit.dart';
import 'features/auth/presentation/cubit/auth_state.dart';
import 'features/queue/presentation/cubit/queue_cubit.dart';
import 'features/queue/presentation/cubit/queue_state.dart';
import 'features/queue/presentation/pages/home_page.dart';
import 'features/queue/presentation/pages/my_tickets_page.dart';
import 'features/queue/presentation/pages/my_led_queues_page.dart';
import 'features/auth/presentation/pages/profile_page.dart';
import 'core/notifications/queue_notification_service.dart';
import 'injection_container.dart';

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  void _initializeData() {
    final authState = context.read<AuthCubit>().state;
    if (authState is Authenticated) {
      final cubit = context.read<QueueCubit>();
      cubit.loadQueues();
      cubit.loadUserTickets(authState.user.id);
      cubit.loadLedQueues(authState.user.id);
      sl<QueueNotificationService>().requestPermission();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, authState) {
        if (authState is! Authenticated) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        const pages = [
          HomePage(),
          MyTicketsPage(),
          MyLedQueuesPage(),
          ProfilePage(),
        ];

        return BlocListener<QueueCubit, QueueState>(
          listenWhen: (p, c) => p.queueAlertMessage != c.queueAlertMessage,
          listener: (context, state) {
            final alert = state.queueAlertMessage;
            if (alert == null) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(alert)),
            );
            context.read<QueueCubit>().clearQueueAlert();
          },
          child: Scaffold(
            body: IndexedStack(
              index: _currentIndex,
              children: pages,
            ),
            bottomNavigationBar: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (index) {
                setState(() => _currentIndex = index);
                final cubit = context.read<QueueCubit>();
                if (index == 1) {
                  cubit.loadUserTickets(authState.user.id);
                }
                if (index == 2) {
                  cubit.loadLedQueues(authState.user.id);
                }
              },
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.home_outlined),
                  activeIcon: Icon(Icons.home),
                  label: 'Home',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.confirmation_number_outlined),
                  activeIcon: Icon(Icons.confirmation_number),
                  label: 'My Tickets',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.queue_play_next_outlined),
                  activeIcon: Icon(Icons.queue_play_next),
                  label: 'My Queues',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person_outlined),
                  activeIcon: Icon(Icons.person),
                  label: 'Profile',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
