import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/conversation_entity.dart';
import '../repositories/conversations_repository.dart';

class GetConversationsUseCase {
  final ConversationsRepository repository;
  GetConversationsUseCase(this.repository);
  Future<Either<Failure, List<ConversationEntity>>> call(String uid) =>
      repository.getConversations(uid);
}

/// Streams real-time conversation list updates.
class WatchConversationsUseCase {
  final ConversationsRepository repository;
  WatchConversationsUseCase(this.repository);
  Stream<List<ConversationEntity>> call(String uid) =>
      repository.watchConversations(uid);
}

class CreateConversationUseCase {
  final ConversationsRepository repository;
  CreateConversationUseCase(this.repository);
  Future<Either<Failure, ConversationEntity>> call(String uid, String title) =>
      repository.createConversation(uid, title);
}

class DeleteConversationUseCase {
  final ConversationsRepository repository;
  DeleteConversationUseCase(this.repository);
  Future<Either<Failure, void>> call(String conversationId) =>
      repository.deleteConversation(conversationId);
}

class RenameConversationUseCase {
  final ConversationsRepository repository;
  RenameConversationUseCase(this.repository);
  Future<Either<Failure, void>> call(
          String conversationId, String newTitle) =>
      repository.renameConversation(conversationId, newTitle);
}
