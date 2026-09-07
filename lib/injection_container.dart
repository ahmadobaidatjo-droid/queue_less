import 'package:get_it/get_it.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/presentation/cubit/auth_cubit.dart';

import 'features/queue/data/repositories/queue_repository_impl.dart';
import 'features/queue/domain/repositories/queue_repository.dart';
import 'features/queue/presentation/cubit/queue_cubit.dart';
import 'core/notifications/queue_notification_service.dart';

final sl = GetIt.instance;

Future<void> initDependencies() async {
  sl.registerLazySingleton(() => FirebaseAuth.instance);
  sl.registerLazySingleton(() => FirebaseFirestore.instance);

  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(
      firebaseAuth: sl(),
      firestore: sl(),
    ),
  );

  sl.registerLazySingleton<QueueRepository>(
    () => QueueRepositoryImpl(firestore: sl()),
  );

  sl.registerLazySingleton(() => QueueNotificationService());

  sl.registerFactory(() => AuthCubit(authRepository: sl()));
  sl.registerFactory(
    () => QueueCubit(
      queueRepository: sl(),
      notifications: sl(),
    ),
  );
}
