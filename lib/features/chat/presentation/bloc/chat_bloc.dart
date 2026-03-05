import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

import '../../domain/entities/message_entity.dart';
import '../../domain/repositories/chat_repository.dart';
import '../../domain/usecases/chat_usecases.dart';

part 'chat_event.dart';
part 'chat_state.dart';

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final SendMessageUseCase sendMessage;
  final GetMessagesUseCase getMessages;
  final RetryMessageUseCase retryMessage;
  final ChatRepository chatRepository;

  StreamSubscription<List<MessageEntity>>? _messagesSubscription;

  ChatBloc({
    required this.sendMessage,
    required this.getMessages,
    required this.retryMessage,
    required this.chatRepository,
  }) : super(ChatInitial()) {
    on<LoadMessagesEvent>(_onLoad);
    on<SendMessageEvent>(_onSend);
    on<RetryMessageEvent>(_onRetry);
    on<MessagesUpdatedEvent>(_onUpdated);
    on<StopWatchingEvent>(_onStop);
  }

  Future<void> _onLoad(
      LoadMessagesEvent event, Emitter<ChatState> emit) async {
    emit(ChatLoading());

    // Cancel previous subscription
    await _messagesSubscription?.cancel();

    // Subscribe to real-time updates
    _messagesSubscription =
        chatRepository.watchMessages(event.conversationId).listen(
      (messages) {
        add(MessagesUpdatedEvent(messages));
      },
      onError: (e) {
        add(MessagesUpdatedEvent([]));
      },
    );
  }

  void _onUpdated(MessagesUpdatedEvent event, Emitter<ChatState> emit) {
    final isStreaming = event.messages.any(
      (m) => m.status == MessageStatus.streaming,
    );
    emit(ChatLoaded(
      messages: event.messages,
      isStreaming: isStreaming,
    ));
  }

  Future<void> _onSend(
      SendMessageEvent event, Emitter<ChatState> emit) async {
    final result = await sendMessage(
      event.conversationId,
      event.content,
      event.userId,
    );
    result.fold(
      (failure) => emit(ChatError(failure.message)),
      (_) {
        // Messages will update via stream subscription
      },
    );
  }

  Future<void> _onRetry(
      RetryMessageEvent event, Emitter<ChatState> emit) async {
    final result = await retryMessage(
      event.conversationId,
      event.messageId,
      event.userId,
    );
    result.fold(
      (failure) => emit(ChatError(failure.message)),
      (_) {},
    );
  }

  void _onStop(StopWatchingEvent event, Emitter<ChatState> emit) {
    _messagesSubscription?.cancel();
    _messagesSubscription = null;
  }

  @override
  Future<void> close() {
    _messagesSubscription?.cancel();
    return super.close();
  }
}
