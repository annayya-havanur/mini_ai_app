import 'package:dartz/dartz.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/message_entity.dart';
import '../../domain/repositories/chat_repository.dart';
import '../datasources/chat_local_datasource.dart';
import '../datasources/chat_remote_datasource.dart';

class ChatRepositoryImpl implements ChatRepository {
  final ChatRemoteDataSource remote;
  final ChatLocalDataSource local;

  ChatRepositoryImpl({required this.remote, required this.local});

  @override
  Future<Either<Failure, List<MessageEntity>>> getMessages(
      String conversationId) async {
    try {
      final messages = await remote.getMessages(conversationId);
      await local.cacheMessages(conversationId, messages);
      return Right(messages);
    } on ServerException catch (e) {
      try {
        final cached = await local.getCachedMessages(conversationId);
        return Right(cached);
      } catch (_) {
        return Left(ServerFailure(e.message));
      }
    } on NetworkException catch (e) {
      try {
        final cached = await local.getCachedMessages(conversationId);
        return Right(cached);
      } catch (_) {
        return Left(NetworkFailure(e.message));
      }
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, MessageEntity>> sendMessage(
      String conversationId, String content, String userId) async {
    try {
      final message = await remote.sendMessage(conversationId, content, userId);
      return Right(message);
    } on RateLimitException catch (e) {
      return Left(RateLimitFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, MessageEntity>> retryMessage(
      String conversationId, String messageId, String userId) async {
    try {
      final message =
          await remote.retryMessage(conversationId, messageId, userId);
      return Right(message);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Stream<List<MessageEntity>> watchMessages(String conversationId) {
    return remote.watchMessages(conversationId);
  }
}
