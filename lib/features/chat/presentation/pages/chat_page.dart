import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/entities/message_entity.dart';
import '../bloc/chat_bloc.dart';

class ChatPage extends StatefulWidget {
  final String conversationId;
  final String conversationTitle;

  const ChatPage({
    super.key,
    required this.conversationId,
    this.conversationTitle = 'AI Chat',
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with TickerProviderStateMixin {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();
  late final AnimationController _typingAnimCtrl;
  bool _canSend = false;

  @override
  void initState() {
    super.initState();
    _typingAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    context
        .read<ChatBloc>()
        .add(LoadMessagesEvent(widget.conversationId));

    _textController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final has = _textController.text.trim().isNotEmpty;
    if (has != _canSend) setState(() => _canSend = has);
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _scrollController.dispose();
    _typingAnimCtrl.dispose();
    _focusNode.dispose();
    // Tell BLoC to stop the Firestore subscription
    context.read<ChatBloc>().add(StopWatchingEvent());
    super.dispose();
  }

  void _scrollToBottom({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final max = _scrollController.position.maxScrollExtent;
      if (animated) {
        _scrollController.animateTo(
          max,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(max);
      }
    });
  }

  void _sendMessage() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return;

    _textController.clear();
    // Keep focus so keyboard stays up
    _focusNode.requestFocus();

    context.read<ChatBloc>().add(SendMessageEvent(
          conversationId: widget.conversationId,
          content: text,
          userId: auth.user.uid,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      // resizeToAvoidBottomInset handles keyboard pushing content up
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.conversationTitle,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // ── AI mode banner (debug only) ─────────────────────────────
            if (kDebugMode) const _AiModeBanner(),
            // ── Messages area ───────────────────────────────────────────
            Expanded(
              child: BlocConsumer<ChatBloc, ChatState>(
                listener: (context, state) {
                  if (state is ChatLoaded) _scrollToBottom();
                  if (state is ChatError) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(state.message),
                        backgroundColor: Colors.red.shade700,
                        behavior: SnackBarBehavior.floating,
                        action: SnackBarAction(
                          label: 'OK',
                          textColor: Colors.white,
                          onPressed: () {},
                        ),
                      ),
                    );
                  }
                },
                builder: (context, state) {
                  if (state is ChatLoading) {
                    return const Center(
                      child: CircularProgressIndicator(
                          color: Color(0xFF6C63FF)),
                    );
                  }

                  if (state is ChatLoaded) {
                    if (state.messages.isEmpty) {
                      return _EmptyChatHint(
                        onSuggestion: (s) {
                          _textController.text = s;
                          _focusNode.requestFocus();
                        },
                      );
                    }
                    return _MessageList(
                      messages: state.messages,
                      scrollController: _scrollController,
                      typingAnimCtrl: _typingAnimCtrl,
                      conversationId: widget.conversationId,
                    );
                  }

                  return const SizedBox.shrink();
                },
              ),
            ),

            // ── Input bar ───────────────────────────────────────────────
            _InputBar(
              controller: _textController,
              focusNode: _focusNode,
              canSend: _canSend,
              onSend: _sendMessage,
              isDark: isDark,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Message list ─────────────────────────────────────────────────────────────

class _MessageList extends StatelessWidget {
  final List<MessageEntity> messages;
  final ScrollController scrollController;
  final AnimationController typingAnimCtrl;
  final String conversationId;

  const _MessageList({
    required this.messages,
    required this.scrollController,
    required this.typingAnimCtrl,
    required this.conversationId,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      itemCount: messages.length,
      itemBuilder: (context, i) {
        final msg = messages[i];
        return _MessageBubble(
          key: ValueKey(msg.id),
          message: msg,
          typingAnimCtrl: typingAnimCtrl,
          onRetry: () {
            final auth = context.read<AuthBloc>().state;
            if (auth is AuthAuthenticated) {
              context.read<ChatBloc>().add(RetryMessageEvent(
                    conversationId: conversationId,
                    messageId: msg.id,
                    userId: auth.user.uid,
                  ));
            }
          },
        );
      },
    );
  }
}

// ─── Message bubble ───────────────────────────────────────────────────────────

class _MessageBubble extends StatelessWidget {
  final MessageEntity message;
  final AnimationController typingAnimCtrl;
  final VoidCallback onRetry;

  const _MessageBubble({
    super.key,
    required this.message,
    required this.typingAnimCtrl,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == MessageRole.user;
    final isStreaming = message.status == MessageStatus.streaming;
    final isError = message.status == MessageStatus.error;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final maxWidth = MediaQuery.of(context).size.width * 0.78;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // AI avatar
          if (!isUser) ...[
            _AiAvatar(),
            const SizedBox(width: 8),
          ],

          // Bubble + timestamp
          Flexible(
            child: Column(
              crossAxisAlignment: isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                // Bubble
                GestureDetector(
                  onLongPress: () {
                    if (message.content.isNotEmpty) {
                      Clipboard.setData(
                          ClipboardData(text: message.content));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Copied to clipboard'),
                          duration: Duration(seconds: 1),
                        ),
                      );
                    }
                  },
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: isUser
                          ? const BoxDecoration(
                              gradient: AppTheme.userBubbleGradient,
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(18),
                                topRight: Radius.circular(18),
                                bottomLeft: Radius.circular(18),
                                bottomRight: Radius.circular(4),
                              ),
                            )
                          : BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E1E35)
                                  : Colors.white,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(4),
                                topRight: Radius.circular(18),
                                bottomLeft: Radius.circular(18),
                                bottomRight: Radius.circular(18),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(
                                      isDark ? 0.25 : 0.07),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                      child: isStreaming && message.content.isEmpty
                          ? _TypingDots(ctrl: typingAnimCtrl)
                          : Text(
                              message.content,
                              style: TextStyle(
                                color: isUser
                                    ? Colors.white
                                    : isDark
                                        ? Colors.white
                                        : const Color(0xFF1A1A2E),
                                fontSize: 15,
                                height: 1.55,
                              ),
                            ),
                    ),
                  ),
                ),

                // Timestamp row
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      DateFormat('h:mm a').format(message.createdAt),
                      style: TextStyle(
                          fontSize: 11, color: Colors.grey.shade500),
                    ),
                    if (isStreaming) ...[
                      const SizedBox(width: 5),
                      SizedBox(
                        width: 10,
                        height: 10,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.5,
                          color: Colors.grey.shade400,
                        ),
                      ),
                    ],
                    if (isError) ...[
                      const SizedBox(width: 5),
                      GestureDetector(
                        onTap: onRetry,
                        child: Row(
                          children: [
                            const Icon(Icons.refresh,
                                size: 13, color: Colors.red),
                            const SizedBox(width: 2),
                            Text('Retry',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.red.shade400)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          if (isUser) const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _AiAvatar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        gradient: AppTheme.userBubbleGradient,
        borderRadius: BorderRadius.circular(9),
      ),
      child: const Icon(Icons.auto_awesome_rounded,
          size: 15, color: Colors.white),
    );
  }
}

// ─── Typing dots ──────────────────────────────────────────────────────────────

class _TypingDots extends StatelessWidget {
  final AnimationController ctrl;
  const _TypingDots({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 20,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(3, (i) {
          return AnimatedBuilder(
            animation: ctrl,
            builder: (_, __) {
              // Stagger each dot by 0.18
              final phase = ((ctrl.value + i * 0.18) % 1.0);
              final scale = 0.6 + 0.4 * (1 - (phase - 0.5).abs() * 2).clamp(0.0, 1.0);
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: 7 * scale,
                height: 7 * scale,
                decoration: BoxDecoration(
                  color: const Color(0xFF6C63FF).withOpacity(0.5 + 0.5 * scale),
                  shape: BoxShape.circle,
                ),
              );
            },
          );
        }),
      ),
    );
  }
}

// ─── Input bar ────────────────────────────────────────────────────────────────

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool canSend;
  final VoidCallback onSend;
  final bool isDark;

  const _InputBar({
    required this.controller,
    required this.focusNode,
    required this.canSend,
    required this.onSend,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF0D0D1A)
            : const Color(0xFFF5F5FF),
        border: Border(
          top: BorderSide(
            color: isDark
                ? Colors.white.withOpacity(0.07)
                : Colors.black.withOpacity(0.07),
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Text field
          Expanded(
            child: Container(
              constraints: const BoxConstraints(maxHeight: 120),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1E1E35)
                    : Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                maxLines: null, // expands naturally
                minLines: 1,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(
                  fontSize: 15,
                  color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                ),
                decoration: InputDecoration(
                  hintText: 'Message AI...',
                  hintStyle: TextStyle(
                    color: isDark
                        ? Colors.white.withOpacity(0.3)
                        : Colors.grey.shade400,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18, vertical: 12),
                ),
                onSubmitted: (_) {
                  if (canSend) onSend();
                },
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Send button
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: canSend ? AppTheme.userBubbleGradient : null,
              color: canSend ? null : Colors.grey.withOpacity(0.15),
              shape: BoxShape.circle,
              boxShadow: canSend
                  ? [
                      BoxShadow(
                        color: const Color(0xFF6C63FF).withOpacity(0.4),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      )
                    ]
                  : null,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: canSend ? onSend : null,
                borderRadius: BorderRadius.circular(23),
                child: Icon(
                  Icons.send_rounded,
                  color: canSend ? Colors.white : Colors.grey.shade400,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Empty chat hint ──────────────────────────────────────────────────────────

class _EmptyChatHint extends StatelessWidget {
  final void Function(String) onSuggestion;
  const _EmptyChatHint({required this.onSuggestion});

  static const _suggestions = [
    '💡 Explain quantum computing simply',
    '✍️ Write a short poem about the ocean',
    '🐛 Help me debug my Flutter code',
    '🌍 Benefits of renewable energy?',
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: AppTheme.userBubbleGradient,
                borderRadius: BorderRadius.circular(26),
              ),
              child: const Icon(Icons.auto_awesome_rounded,
                  size: 44, color: Colors.white),
            ),
            const SizedBox(height: 20),
            const Text(
              'How can I help you?',
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Try one of these prompts or type your own.',
              style: TextStyle(color: Colors.grey.shade500),
            ),
            const SizedBox(height: 24),
            ..._suggestions.map((s) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _SuggestionChip(
                    label: s,
                    isDark: isDark,
                    onTap: () => onSuggestion(s),
                  ),
                )),
          ],
        ),
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  final String label;
  final bool isDark;
  final VoidCallback onTap;

  const _SuggestionChip({
    required this.label,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF16162A)
                  : Colors.white.withOpacity(0.85),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: const Color(0xFF6C63FF).withOpacity(0.25)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withOpacity(isDark ? 0.18 : 0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Text(label,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w500)),
          ),
        ),
      ),
    );
  }
}

// ─── AI Mode Banner (shown only in debug builds) ──────────────────────────────

class _AiModeBanner extends StatelessWidget {
  const _AiModeBanner();

  static const _placeholders = {
    '',
    'your_openai_api_key_here',
    'sk-xxxxxxxx',
  };

  @override
  Widget build(BuildContext context) {
    final raw = dotenv.maybeGet('OPENAI_API_KEY')?.trim() ?? '';
    final isReal = raw.isNotEmpty && !_placeholders.contains(raw);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      color: isReal
          ? Colors.green.shade700.withOpacity(0.85)
          : Colors.orange.shade700.withOpacity(0.85),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isReal ? Icons.cloud_done_outlined : Icons.science_outlined,
            size: 13,
            color: Colors.white.withOpacity(0.9),
          ),
          const SizedBox(width: 6),
          Text(
            isReal
                ? 'OpenAI gpt-4o-mini  •  debug'
                : 'Simulation mode  •  add OPENAI_API_KEY to .env',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withOpacity(0.9),
              fontWeight: FontWeight.w500,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
