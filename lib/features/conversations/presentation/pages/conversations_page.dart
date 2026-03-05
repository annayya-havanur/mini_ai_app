import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/entities/conversation_entity.dart';
import '../bloc/conversations_bloc.dart';

class ConversationsPage extends StatefulWidget {
  const ConversationsPage({super.key});

  @override
  State<ConversationsPage> createState() => _ConversationsPageState();
}

class _ConversationsPageState extends State<ConversationsPage> {
  @override
  void initState() {
    super.initState();
    _startWatching();
  }

  void _startWatching() {
    final auth = context.read<AuthBloc>().state;
    if (auth is AuthAuthenticated) {
      context
          .read<ConversationsBloc>()
          .add(WatchConversationsEvent(auth.user.uid));
    }
  }

  void _createConversation() {
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return;
    final now = DateTime.now();
    final title =
        'Chat ${now.day}/${now.month} ${now.hour}:${now.minute.toString().padLeft(2, '0')}';
    context
        .read<ConversationsBloc>()
        .add(CreateConversationEvent(auth.user.uid, title));
  }

  void _onBlocState(BuildContext ctx, ConversationsState state) {
    // ConversationCreated → navigate. Bloc has already emitted ConversationsLoaded
    // right after, so popping back renders the updated list immediately.
    if (state is ConversationCreated) {
      ctx.push(
        '/chat/${state.conversation.id}',
        extra: state.conversation.title,
      );
    }
    if (state is ConversationsError) {
      ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
        content: Text(state.message),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Mini AI Chat'),
        actions: [
          if (user != null && user.isAnonymous)
            TextButton(
              onPressed: _showLinkAccountSheet,
              child: const Text('Sign In',
                  style: TextStyle(
                      color: Color(0xFF6C63FF),
                      fontWeight: FontWeight.w700)),
            ),
          _ProfileMenu(user: user),
          const SizedBox(width: 8),
        ],
      ),
      body: BlocConsumer<ConversationsBloc, ConversationsState>(
        listener: _onBlocState,
        // Skip rebuilding for ConversationCreated — we just navigated.
        // The immediately-following ConversationsLoaded WILL rebuild.
        buildWhen: (_, curr) => curr is! ConversationCreated,
        builder: (context, state) {
          if (state is ConversationsLoading) {
            return const Center(
                child:
                    CircularProgressIndicator(color: Color(0xFF6C63FF)));
          }

          final convs = state is ConversationsLoaded
              ? state.conversations
              : <ConversationEntity>[];

          if (convs.isEmpty) {
            return _EmptyState(onNewChat: _createConversation);
          }

          return _ConversationsList(
            conversations: convs,
            onTap: (c) => context.push('/chat/${c.id}', extra: c.title),
            onDelete: (id) => context
                .read<ConversationsBloc>()
                .add(DeleteConversationEvent(id)),
            onRename: (id, t) => _showRenameDialog(id, t),
          );
        },
      ),
      // Single FAB — hidden when list empty; empty state has its own CTA
      floatingActionButton: BlocBuilder<ConversationsBloc, ConversationsState>(
        buildWhen: (_, s) => s is ConversationsLoaded || s is ConversationsInitial,
        builder: (_, state) {
          final show =
              state is ConversationsLoaded && state.conversations.isNotEmpty;
          if (!show) return const SizedBox.shrink();
          return FloatingActionButton.extended(
            heroTag: 'fab_new_chat',
            onPressed: _createConversation,
            backgroundColor: const Color(0xFF6C63FF),
            icon: const Icon(Icons.add, color: Colors.white),
            label: const Text('New Chat',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          );
        },
      ),
    );
  }

  void _showRenameDialog(String id, String current) {
    final ctrl = TextEditingController(text: current);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Rename Chat'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'New title'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              if (ctrl.text.trim().isNotEmpty) {
                context
                    .read<ConversationsBloc>()
                    .add(RenameConversationEvent(id, ctrl.text.trim()));
              }
            },
            child: const Text('Rename'),
          ),
        ],
      ),
    );
  }

  void _showLinkAccountSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => BlocProvider.value(
        value: context.read<AuthBloc>(),
        child: Padding(
          padding: EdgeInsets.only(
            left: 28,
            right: 28,
            top: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 28,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 20),
              const Text('Save your chat history',
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text('Link your account to keep conversations across devices.',
                  style: TextStyle(color: Colors.grey.shade500)),
              const SizedBox(height: 24),
              _LinkButton(
                label: 'Link with Google',
                icon: const Text('G',
                    style: TextStyle(
                        color: Color(0xFF4285F4),
                        fontWeight: FontWeight.w800,
                        fontSize: 18)),
                onTap: () {
                  Navigator.pop(context);
                  context
                      .read<AuthBloc>()
                      .add(AuthLinkWithGoogleEvent());
                },
              ),
              const SizedBox(height: 12),
              _LinkButton(
                label: 'Link with Apple',
                icon: const Icon(Icons.apple, size: 22),
                onTap: () {
                  Navigator.pop(context);
                  context
                      .read<AuthBloc>()
                      .add(AuthLinkWithAppleEvent());
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Profile menu ─────────────────────────────────────────────────────────────

class _ProfileMenu extends StatelessWidget {
  final dynamic user;
  const _ProfileMenu({required this.user});

  @override
  Widget build(BuildContext context) {
    final initial = user?.displayName?.isNotEmpty == true
        ? (user!.displayName as String)[0].toUpperCase()
        : user?.email?.isNotEmpty == true
            ? (user!.email as String)[0].toUpperCase()
            : 'G';

    return PopupMenuButton<String>(
      icon: CircleAvatar(
        radius: 16,
        backgroundImage: user?.photoUrl != null
            ? NetworkImage(user!.photoUrl as String)
            : null,
        backgroundColor: const Color(0xFF6C63FF),
        child: user?.photoUrl == null
            ? Text(initial,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700))
            : null,
      ),
      onSelected: (v) {
        if (v == 'signout') {
          context.read<AuthBloc>().add(AuthSignOutEvent());
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                user?.displayName ??
                    (user?.isAnonymous == true ? 'Guest User' : ''),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (user?.email != null)
                Text(user!.email as String,
                    style: TextStyle(
                        fontSize: 12, color: Colors.grey.shade500)),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'signout',
          child: Row(children: [
            Icon(Icons.logout, size: 18),
            SizedBox(width: 8),
            Text('Sign Out'),
          ]),
        ),
      ],
    );
  }
}

// ─── Empty state ──────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final VoidCallback onNewChat;
  const _EmptyState({required this.onNewChat});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: AppTheme.userBubbleGradient,
                borderRadius: BorderRadius.circular(28),
              ),
              child: const Icon(Icons.chat_bubble_outline,
                  size: 48, color: Colors.white),
            ),
            const SizedBox(height: 24),
            const Text('No conversations yet',
                style:
                    TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Text(
              'Tap the button below to start your\nfirst AI conversation.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.grey.shade500, height: 1.6, fontSize: 15),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onNewChat,
                icon: const Icon(Icons.add),
                label: const Text('Start New Chat'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6C63FF),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  textStyle: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Conversations list ───────────────────────────────────────────────────────

class _ConversationsList extends StatelessWidget {
  final List<ConversationEntity> conversations;
  final void Function(ConversationEntity) onTap;
  final void Function(String) onDelete;
  final void Function(String, String) onRename;

  const _ConversationsList({
    required this.conversations,
    required this.onTap,
    required this.onDelete,
    required this.onRename,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: conversations.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (ctx, i) {
        final c = conversations[i];
        return _Tile(
          key: ValueKey(c.id),
          conv: c,
          onTap: () => onTap(c),
          onDelete: () => onDelete(c.id),
          onRename: () => onRename(c.id, c.title),
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  final ConversationEntity conv;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback onRename;

  const _Tile({
    super.key,
    required this.conv,
    required this.onTap,
    required this.onDelete,
    required this.onRename,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Dismissible(
      key: ValueKey('d-${conv.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
            color: Colors.red.shade700,
            borderRadius: BorderRadius.circular(16)),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (_) async => await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Delete chat?'),
              content: Text(
                  'Delete "${conv.title}"? This cannot be undone.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel')),
                TextButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Delete',
                        style: TextStyle(color: Colors.red))),
              ],
            ),
          ) ??
          false,
      onDismissed: (_) => onDelete(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF16162A)
                  : Colors.white.withOpacity(0.9),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withOpacity(isDark ? 0.2 : 0.06),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: AppTheme.userBubbleGradient,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.chat_bubble_outline,
                      color: Colors.white, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(conv.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 15),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 3),
                      Text(
                          conv.lastMessage ?? _fmt(conv.updatedAt),
                          style: TextStyle(
                              fontSize: 13, color: Colors.grey.shade500),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Icon(Icons.more_vert,
                      color: Colors.grey.shade400, size: 20),
                  onSelected: (v) {
                    if (v == 'rename') onRename();
                    if (v == 'delete') onDelete();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: 'rename',
                        child: Row(children: [
                          Icon(Icons.edit, size: 18),
                          SizedBox(width: 8),
                          Text('Rename')
                        ])),
                    PopupMenuItem(
                        value: 'delete',
                        child: Row(children: [
                          Icon(Icons.delete_outline,
                              size: 18, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Delete',
                              style: TextStyle(color: Colors.red))
                        ])),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _fmt(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inDays == 0) return DateFormat('h:mm a').format(dt);
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return DateFormat('EEEE').format(dt);
    return DateFormat('MMM d').format(dt);
  }
}

class _LinkButton extends StatelessWidget {
  final String label;
  final Widget icon;
  final VoidCallback onTap;
  const _LinkButton(
      {required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: icon,
      label: Text(label),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
