import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  final String message;
  const Failure(this.message);
  @override
  List<Object> get props => [message];
}

class ServerFailure extends Failure {
  const ServerFailure([String m = 'Server error']) : super(m);
}

class NetworkFailure extends Failure {
  const NetworkFailure([String m = 'No internet connection']) : super(m);
}

class AuthFailure extends Failure {
  const AuthFailure([String m = 'Authentication failed']) : super(m);
}

class CacheFailure extends Failure {
  const CacheFailure([String m = 'Cache error']) : super(m);
}

class RateLimitFailure extends Failure {
  const RateLimitFailure([String m = 'Too many requests']) : super(m);
}
