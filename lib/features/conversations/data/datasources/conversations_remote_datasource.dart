import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/exceptions.dart';
import 'conversation_model.dart';

abstract class ConversationsRemoteDataSource {
  Future<List<ConversationModel>> getConversations(String uid);

  /// Real-time stream of conversations ordered by updatedAt desc.
  Stream<List<ConversationModel>> watchConversations(String uid);

  Future<ConversationModel> createConversation(String uid, String title);
  Future<void> deleteConversation(String conversationId);
  Future<void> renameConversation(String conversationId, String newTitle);
}

class ConversationsRemoteDataSourceImpl
    implements ConversationsRemoteDataSource {
  final FirebaseFirestore firestore;
  final _uuid = const Uuid();

  ConversationsRemoteDataSourceImpl({required this.firestore});

  Query<Map<String, dynamic>> _conversationsQuery(String uid) => firestore
      .collection('conversations')
      .where('ownerUid', isEqualTo: uid)
      .orderBy('updatedAt', descending: true);

  @override
  Future<List<ConversationModel>> getConversations(String uid) async {
    try {
      final snap = await _conversationsQuery(uid).get();
      return snap.docs.map(ConversationModel.fromFirestore).toList();
    } catch (e) {
      throw ServerException('Failed to load conversations: $e');
    }
  }

  @override
  Stream<List<ConversationModel>> watchConversations(String uid) {
    return _conversationsQuery(uid).snapshots().map(
          (snap) =>
              snap.docs.map(ConversationModel.fromFirestore).toList(),
        );
  }

  @override
  Future<ConversationModel> createConversation(
      String uid, String title) async {
    try {
      final id = _uuid.v4();
      final now = DateTime.now();
      final model = ConversationModel(
        id: id,
        ownerUid: uid,
        title: title,
        createdAt: now,
        updatedAt: now,
      );
      await firestore
          .collection('conversations')
          .doc(id)
          .set(model.toJson());
      return model;
    } catch (e) {
      throw ServerException('Failed to create conversation: $e');
    }
  }

  @override
  Future<void> deleteConversation(String conversationId) async {
    try {
      // Delete messages sub-collection in a batch
      final msgs = await firestore
          .collection('conversations')
          .doc(conversationId)
          .collection('messages')
          .get();
      final batch = firestore.batch();
      for (final doc in msgs.docs) {
        batch.delete(doc.reference);
      }
      batch.delete(
          firestore.collection('conversations').doc(conversationId));
      await batch.commit();
    } catch (e) {
      throw ServerException('Failed to delete conversation: $e');
    }
  }

  @override
  Future<void> renameConversation(
      String conversationId, String newTitle) async {
    try {
      await firestore
          .collection('conversations')
          .doc(conversationId)
          .update({
        'title': newTitle,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw ServerException('Failed to rename conversation: $e');
    }
  }
}
