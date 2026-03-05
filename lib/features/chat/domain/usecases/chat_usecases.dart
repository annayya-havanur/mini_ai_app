import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/message_entity.dart';
import '../repositories/chat_repository.dart';

class GetMessagesUseCase {
  final ChatRepository repository;
  GetMessagesUseCase(this.repository);
  Future<Either<Failure, List<MessageEntity>>> call(String conversationId) =>
      repository.getMessages(conversationId);
}

class SendMessageUseCase {
  final ChatRepository repository;
  SendMessageUseCase(this.repository);
  Future<Either<Failure, MessageEntity>> call(
          String conversationId, String content, String userId) =>
      repository.sendMessage(conversationId, content, userId);
}

class RetryMessageUseCase {
  final ChatRepository repository;
  RetryMessageUseCase(this.repository);
  Future<Either<Failure, MessageEntity>> call(
          String conversationId, String messageId, String userId) =>
      repository.retryMessage(conversationId, messageId, userId);
}
