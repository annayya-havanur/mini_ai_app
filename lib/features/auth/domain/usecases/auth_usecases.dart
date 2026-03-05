import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/user_entity.dart';
import '../repositories/auth_repository.dart';

class SignInAnonymouslyUseCase {
  final AuthRepository repository;
  SignInAnonymouslyUseCase(this.repository);
  Future<Either<Failure, UserEntity>> call() => repository.signInAnonymously();
}

class SignInWithGoogleUseCase {
  final AuthRepository repository;
  SignInWithGoogleUseCase(this.repository);
  Future<Either<Failure, UserEntity>> call() => repository.signInWithGoogle();
}

class SignInWithAppleUseCase {
  final AuthRepository repository;
  SignInWithAppleUseCase(this.repository);
  Future<Either<Failure, UserEntity>> call() => repository.signInWithApple();
}

class SignOutUseCase {
  final AuthRepository repository;
  SignOutUseCase(this.repository);
  Future<Either<Failure, void>> call() => repository.signOut();
}

class GetAuthUserUseCase {
  final AuthRepository repository;
  GetAuthUserUseCase(this.repository);
  Future<Either<Failure, UserEntity?>> call() => repository.getAuthUser();
}

class LinkWithGoogleUseCase {
  final AuthRepository repository;
  LinkWithGoogleUseCase(this.repository);
  Future<Either<Failure, UserEntity>> call() => repository.linkWithGoogle();
}

class LinkWithAppleUseCase {
  final AuthRepository repository;
  LinkWithAppleUseCase(this.repository);
  Future<Either<Failure, UserEntity>> call() => repository.linkWithApple();
}
