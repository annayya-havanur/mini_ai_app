import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/errors/exceptions.dart';
import 'conversation_model.dart';

abstract class ConversationsLocalDataSource {
  Future<void> cacheConversations(
      String uid, List<ConversationModel> conversations);
  Future<List<ConversationModel>> getCachedConversations(String uid);
}

class ConversationsLocalDataSourceImpl implements ConversationsLocalDataSource {
  final SharedPreferences prefs;

  ConversationsLocalDataSourceImpl({required this.prefs});

  String _key(String uid) => 'conversations_$uid';

  @override
  Future<void> cacheConversations(
      String uid, List<ConversationModel> conversations) async {
    try {
      final json =
          jsonEncode(conversations.map((c) => c.toCacheJson()).toList());
      await prefs.setString(_key(uid), json);
    } catch (_) {
      throw const CacheException('Failed to cache conversations');
    }
  }

  @override
  Future<List<ConversationModel>> getCachedConversations(String uid) async {
    final raw = prefs.getString(_key(uid));
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => ConversationModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }
}
