import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/user_entity.dart';

abstract class AuthRepository {
  Future<Either<Failure, UserEntity>> signInAnonymously();
  Future<Either<Failure, UserEntity>> signInWithGoogle();
  Future<Either<Failure, UserEntity>> signInWithApple();
  Future<Either<Failure, UserEntity>> linkWithGoogle();
  Future<Either<Failure, UserEntity>> linkWithApple();
  Future<Either<Failure, void>> signOut();
  Future<Either<Failure, UserEntity?>> getAuthUser();
  Stream<UserEntity?> get authStateChanges;
}
