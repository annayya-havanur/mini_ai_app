import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/conversation_entity.dart';
import '../../domain/usecases/conversations_usecases.dart';

part 'conversations_event.dart';
part 'conversations_state.dart';

class ConversationsBloc
    extends Bloc<ConversationsEvent, ConversationsState> {
  final WatchConversationsUseCase watchConversations;
  final CreateConversationUseCase createConversation;
  final DeleteConversationUseCase deleteConversation;
  final RenameConversationUseCase renameConversation;

  StreamSubscription<List<ConversationEntity>>? _sub;

  /// Always holds the most recent list received from Firestore.
  /// Updated both on stream events AND on optimistic writes so
  /// the UI is never blank when returning from the chat page.
  List<ConversationEntity> _cache = [];

  String? _watchingUid;

  ConversationsBloc({
    required this.watchConversations,
    required this.createConversation,
    required this.deleteConversation,
    required this.renameConversation,
  }) : super(ConversationsInitial()) {
    on<WatchConversationsEvent>(_onWatch);
    on<LoadConversationsEvent>(_onLoad);
    on<_StreamUpdated>(_onStreamUpdated);
    on<CreateConversationEvent>(_onCreate);
    on<DeleteConversationEvent>(_onDelete);
    on<RenameConversationEvent>(_onRename);
  }

  // ── Watch ────────────────────────────────────────────────────────────────

  Future<void> _onWatch(
      WatchConversationsEvent e, Emitter<ConversationsState> emit) async {
    // Don't restart the same stream
    if (e.uid == _watchingUid && _sub != null) return;
    _watchingUid = e.uid;
    await _sub?.cancel();

    // Only show loading spinner on the very first load
    if (_cache.isEmpty) emit(ConversationsLoading());

    _sub = watchConversations(e.uid).listen(
      (list) => add(_StreamUpdated(list)),
      onError: (err) => emit(ConversationsError(err.toString())),
    );
  }

  Future<void> _onLoad(
      LoadConversationsEvent e, Emitter<ConversationsState> emit) async {
    add(WatchConversationsEvent(e.uid));
  }

  void _onStreamUpdated(
      _StreamUpdated e, Emitter<ConversationsState> emit) {
    _cache = e.list;
    emit(ConversationsLoaded(List.unmodifiable(_cache)));
  }

  // ── Create ───────────────────────────────────────────────────────────────

  Future<void> _onCreate(
      CreateConversationEvent e, Emitter<ConversationsState> emit) async {
    final result = await createConversation(e.uid, e.title);
    result.fold(
      (f) => emit(ConversationsError(f.message)),
      (conv) {
        // 1. Optimistically insert so the list is ready when we pop back
        if (!_cache.any((c) => c.id == conv.id)) {
          _cache = [conv, ..._cache];
        }
        // 2. Signal navigation — builder stays on current ConversationsLoaded
        //    via buildWhen, listener handles navigation.
        emit(ConversationCreated(conv));
        // 3. Immediately restore list state so returning to this page
        //    never shows a blank or loading screen.
        emit(ConversationsLoaded(List.unmodifiable(_cache)));
      },
    );
  }

  // ── Delete ───────────────────────────────────────────────────────────────

  Future<void> _onDelete(
      DeleteConversationEvent e, Emitter<ConversationsState> emit) async {
    _cache = _cache.where((c) => c.id != e.id).toList();
    emit(ConversationsLoaded(List.unmodifiable(_cache)));
    final result = await deleteConversation(e.id);
    result.fold((f) => emit(ConversationsError(f.message)), (_) {});
  }

  // ── Rename ───────────────────────────────────────────────────────────────

  Future<void> _onRename(
      RenameConversationEvent e, Emitter<ConversationsState> emit) async {
    _cache = _cache.map((c) {
      if (c.id != e.id) return c;
      return ConversationEntity(
        id: c.id,
        ownerUid: c.ownerUid,
        title: e.newTitle,
        createdAt: c.createdAt,
        updatedAt: DateTime.now(),
        lastMessage: c.lastMessage,
      );
    }).toList();
    emit(ConversationsLoaded(List.unmodifiable(_cache)));
    final result = await renameConversation(e.id, e.newTitle);
    result.fold((f) => emit(ConversationsError(f.message)), (_) {});
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
