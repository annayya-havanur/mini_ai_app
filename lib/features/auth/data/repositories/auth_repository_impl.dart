import 'package:dartz/dartz.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_local_datasource.dart';
import '../datasources/auth_remote_datasource.dart';
import '../datasources/user_remote_datasource.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remote;
  final AuthLocalDataSource local;
  final UserRemoteDataSource userRemote;

  AuthRepositoryImpl({
    required this.remote,
    required this.local,
    required this.userRemote,
  });

  @override
  Future<Either<Failure, UserEntity>> signInAnonymously() async {
    try {
      final user = await remote.signInAnonymously();
      await local.cacheUser(user);
      // Fire-and-forget save user to Firestore
      userRemote.saveUser(user).catchError((_) {});
      return Right(user);
    } on AuthException catch (e) {
      return Left(AuthFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } catch (e) {
      return Left(AuthFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, UserEntity>> signInWithGoogle() async {
    try {
      final user = await remote.signInWithGoogle();
      await local.cacheUser(user);
      userRemote.saveUser(user).catchError((_) {});
      return Right(user);
    } on AuthException catch (e) {
      return Left(AuthFailure(e.message));
    } catch (e) {
      return Left(AuthFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, UserEntity>> signInWithApple() async {
    try {
      final user = await remote.signInWithApple();
      await local.cacheUser(user);
      userRemote.saveUser(user).catchError((_) {});
      return Right(user);
    } on AuthException catch (e) {
      return Left(AuthFailure(e.message));
    } catch (e) {
      return Left(AuthFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, UserEntity>> linkWithGoogle() async {
    try {
      final user = await remote.linkWithGoogle();
      await local.cacheUser(user);
      userRemote.saveUser(user).catchError((_) {});
      return Right(user);
    } on AuthException catch (e) {
      return Left(AuthFailure(e.message));
    } catch (e) {
      return Left(AuthFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, UserEntity>> linkWithApple() async {
    try {
      final user = await remote.linkWithApple();
      await local.cacheUser(user);
      userRemote.saveUser(user).catchError((_) {});
      return Right(user);
    } on AuthException catch (e) {
      return Left(AuthFailure(e.message));
    } catch (e) {
      return Left(AuthFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> signOut() async {
    try {
      await remote.signOut();
      await local.clearUser();
      return const Right(null);
    } catch (e) {
      return Left(AuthFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, UserEntity?>> getAuthUser() async {
    try {
      final user = remote.getCurrentUser();
      if (user != null) {
        await local.cacheUser(user);
        return Right(user);
      }
      final cached = await local.getCachedUser();
      return Right(cached);
    } catch (e) {
      return Left(AuthFailure(e.toString()));
    }
  }

  @override
  Stream<UserEntity?> get authStateChanges => remote.authStateChanges;
}
