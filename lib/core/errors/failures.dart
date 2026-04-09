import 'package:equatable/equatable.dart';

sealed class Failure extends Equatable {
  final String message;
  const Failure(this.message);

  @override
  List<Object> get props => [message];
}

class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

class QueueFailure extends Failure {
  const QueueFailure(super.message);
}

class ServerFailure extends Failure {
  const ServerFailure(super.message);
}
