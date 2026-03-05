import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/message_entity.dart';

abstract class ChatRepository {
  Future<Either<Failure, List<MessageEntity>>> getMessages(
      String conversationId);
  Future<Either<Failure, MessageEntity>> sendMessage(
      String conversationId, String content, String userId);
  Future<Either<Failure, MessageEntity>> retryMessage(
      String conversationId, String messageId, String userId);
  Stream<List<MessageEntity>> watchMessages(String conversationId);
}
