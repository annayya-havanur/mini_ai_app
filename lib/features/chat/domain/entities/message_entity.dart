import 'package:equatable/equatable.dart';

enum MessageRole { user, assistant, system }

enum MessageStatus { sending, sent, streaming, done, error }

class MessageEntity extends Equatable {
  final String id;
  final String conversationId;
  final String content;
  final MessageRole role;
  final MessageStatus status;
  final DateTime createdAt;

  const MessageEntity({
    required this.id,
    required this.conversationId,
    required this.content,
    required this.role,
    required this.status,
    required this.createdAt,
  });

  MessageEntity copyWith({
    String? content,
    MessageStatus? status,
  }) {
    return MessageEntity(
      id: id,
      conversationId: conversationId,
      content: content ?? this.content,
      role: role,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props =>
      [id, conversationId, content, role, status, createdAt];
}
