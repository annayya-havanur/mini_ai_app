import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/message_entity.dart';

abstract class ChatLocalDataSource {
  Future<void> cacheMessages(
      String conversationId, List<MessageEntity> messages);
  Future<List<MessageEntity>> getCachedMessages(String conversationId);
}

class ChatLocalDataSourceImpl implements ChatLocalDataSource {
  final SharedPreferences prefs;
  ChatLocalDataSourceImpl({required this.prefs});

  String _key(String id) => 'messages_$id';

  @override
  Future<void> cacheMessages(
      String conversationId, List<MessageEntity> messages) async {
    final json = jsonEncode(messages
        .map((m) => {
              'id': m.id,
              'conversationId': m.conversationId,
              'content': m.content,
              'role': m.role.name,
              'status': m.status.name,
              'createdAt': m.createdAt.toIso8601String(),
            })
        .toList());
    await prefs.setString(_key(conversationId), json);
  }

  @override
  Future<List<MessageEntity>> getCachedMessages(String conversationId) async {
    final raw = prefs.getString(_key(conversationId));
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) {
        final map = e as Map<String, dynamic>;
        return MessageEntity(
          id: map['id'] as String,
          conversationId: map['conversationId'] as String,
          content: map['content'] as String,
          role: MessageRole.values.firstWhere(
              (r) => r.name == map['role'],
              orElse: () => MessageRole.user),
          status: MessageStatus.values.firstWhere(
              (s) => s.name == map['status'],
              orElse: () => MessageStatus.done),
          createdAt: DateTime.parse(map['createdAt'] as String),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }
}
