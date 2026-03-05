part of 'conversations_bloc.dart';

abstract class ConversationsEvent extends Equatable {
  const ConversationsEvent();
  @override
  List<Object?> get props => [];
}

class WatchConversationsEvent extends ConversationsEvent {
  final String uid;
  const WatchConversationsEvent(this.uid);
  @override
  List<Object?> get props => [uid];
}

class LoadConversationsEvent extends ConversationsEvent {
  final String uid;
  const LoadConversationsEvent(this.uid);
  @override
  List<Object?> get props => [uid];
}

class _StreamUpdated extends ConversationsEvent {
  final List<ConversationEntity> list;
  const _StreamUpdated(this.list);
  @override
  List<Object?> get props => [list];
}

class CreateConversationEvent extends ConversationsEvent {
  final String uid;
  final String title;
  const CreateConversationEvent(this.uid, this.title);
  @override
  List<Object?> get props => [uid, title];
}

class DeleteConversationEvent extends ConversationsEvent {
  final String id;
  const DeleteConversationEvent(this.id);
  @override
  List<Object?> get props => [id];
}

class RenameConversationEvent extends ConversationsEvent {
  final String id;
  final String newTitle;
  const RenameConversationEvent(this.id, this.newTitle);
  @override
  List<Object?> get props => [id, newTitle];
}
