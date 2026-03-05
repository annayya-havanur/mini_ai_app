import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/message_entity.dart';

class MessageModel extends MessageEntity {
  const MessageModel({
    required super.id,
    required super.conversationId,
    required super.content,
    required super.role,
    required super.status,
    required super.createdAt,
  });

  factory MessageModel.fromFirestore(
      DocumentSnapshot doc, String conversationId) {
    final data = doc.data() as Map<String, dynamic>;
    return MessageModel(
      id: doc.id,
      conversationId: conversationId,
      content: data['content'] as String? ?? '',
      role: _roleFromString(data['role'] as String? ?? 'user'),
      status: _statusFromString(data['status'] as String? ?? 'done'),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'content': content,
        'role': role.name,
        'status': status.name,
        'createdAt': Timestamp.fromDate(createdAt),
      };

  static MessageRole _roleFromString(String s) {
    switch (s) {
      case 'assistant':
        return MessageRole.assistant;
      case 'system':
        return MessageRole.system;
      default:
        return MessageRole.user;
    }
  }

  static MessageStatus _statusFromString(String s) {
    switch (s) {
      case 'sending':
        return MessageStatus.sending;
      case 'streaming':
        return MessageStatus.streaming;
      case 'error':
        return MessageStatus.error;
      case 'sent':
        return MessageStatus.sent;
      default:
        return MessageStatus.done;
    }
  }
}
