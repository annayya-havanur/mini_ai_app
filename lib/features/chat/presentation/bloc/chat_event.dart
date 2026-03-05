part of 'chat_bloc.dart';

abstract class ChatEvent extends Equatable {
  const ChatEvent();
  @override
  List<Object?> get props => [];
}

class LoadMessagesEvent extends ChatEvent {
  final String conversationId;
  const LoadMessagesEvent(this.conversationId);
  @override
  List<Object?> get props => [conversationId];
}

class SendMessageEvent extends ChatEvent {
  final String conversationId;
  final String content;
  final String userId;
  const SendMessageEvent({
    required this.conversationId,
    required this.content,
    required this.userId,
  });
  @override
  List<Object?> get props => [conversationId, content, userId];
}

class RetryMessageEvent extends ChatEvent {
  final String conversationId;
  final String messageId;
  final String userId;
  const RetryMessageEvent({
    required this.conversationId,
    required this.messageId,
    required this.userId,
  });
  @override
  List<Object?> get props => [conversationId, messageId, userId];
}

class MessagesUpdatedEvent extends ChatEvent {
  final List<MessageEntity> messages;
  const MessagesUpdatedEvent(this.messages);
  @override
  List<Object?> get props => [messages];
}

class StopWatchingEvent extends ChatEvent {}
