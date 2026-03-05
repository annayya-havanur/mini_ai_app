part of 'conversations_bloc.dart';

abstract class ConversationsState extends Equatable {
  const ConversationsState();
  @override
  List<Object?> get props => [];
}

class ConversationsInitial extends ConversationsState {}

class ConversationsLoading extends ConversationsState {}

class ConversationsLoaded extends ConversationsState {
  final List<ConversationEntity> conversations;
  const ConversationsLoaded(this.conversations);
  @override
  List<Object?> get props => [conversations];
}

/// Fired once to trigger navigation. The bloc immediately follows
/// with ConversationsLoaded so the list is ready when user pops back.
class ConversationCreated extends ConversationsState {
  final ConversationEntity conversation;
  const ConversationCreated(this.conversation);
  @override
  List<Object?> get props => [conversation.id];
}

class ConversationsError extends ConversationsState {
  final String message;
  const ConversationsError(this.message);
  @override
  List<Object?> get props => [message];
}
