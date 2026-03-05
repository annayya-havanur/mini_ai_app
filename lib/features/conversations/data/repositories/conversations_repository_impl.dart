import 'package:dartz/dartz.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/conversation_entity.dart';
import '../../domain/repositories/conversations_repository.dart';
import '../datasources/conversations_local_datasource.dart';
import '../datasources/conversations_remote_datasource.dart';

class ConversationsRepositoryImpl implements ConversationsRepository {
  final ConversationsRemoteDataSource remote;
  final ConversationsLocalDataSource local;

  ConversationsRepositoryImpl({required this.remote, required this.local});

  @override
  Future<Either<Failure, List<ConversationEntity>>> getConversations(
      String uid) async {
    try {
      final conversations = await remote.getConversations(uid);
      await local.cacheConversations(uid, conversations);
      return Right(conversations);
    } on ServerException catch (e) {
      try {
        final cached = await local.getCachedConversations(uid);
        return Right(cached);
      } catch (_) {
        return Left(ServerFailure(e.message));
      }
    } on NetworkException catch (e) {
      try {
        final cached = await local.getCachedConversations(uid);
        return Right(cached);
      } catch (_) {
        return Left(NetworkFailure(e.message));
      }
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Stream<List<ConversationEntity>> watchConversations(String uid) {
    return remote.watchConversations(uid);
  }

  @override
  Future<Either<Failure, ConversationEntity>> createConversation(
      String uid, String title) async {
    try {
      final conversation = await remote.createConversation(uid, title);
      return Right(conversation);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteConversation(
      String conversationId) async {
    try {
      await remote.deleteConversation(conversationId);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> renameConversation(
      String conversationId, String newTitle) async {
    try {
      await remote.renameConversation(conversationId, newTitle);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}
