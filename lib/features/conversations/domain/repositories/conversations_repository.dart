import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/conversation_entity.dart';

abstract class ConversationsRepository {
  /// One-time fetch (with local cache fallback).
  Future<Either<Failure, List<ConversationEntity>>> getConversations(String uid);

  /// Real-time Firestore stream — use this for live UI updates.
  Stream<List<ConversationEntity>> watchConversations(String uid);

  Future<Either<Failure, ConversationEntity>> createConversation(
      String uid, String title);
  Future<Either<Failure, void>> deleteConversation(String conversationId);
  Future<Either<Failure, void>> renameConversation(
      String conversationId, String newTitle);
}
