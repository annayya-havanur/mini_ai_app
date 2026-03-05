import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/chat/presentation/bloc/chat_bloc.dart';
import 'features/chat/presentation/pages/chat_page.dart';
import 'features/conversations/presentation/pages/conversations_page.dart';
import 'injection_container.dart' as di;

/// Wraps GoRouter so it can hold a reference to AuthBloc and the
/// ChangeNotifier that triggers redirect re-evaluation.
class AppRouter {
  final AuthBloc authBloc;
  late final GoRouter router;

  AppRouter({required this.authBloc}) {
    final notifier = _AuthChangeNotifier();
    // Drive the notifier from the BLoC stream
    authBloc.stream.listen((_) => notifier.notify());

    router = GoRouter(
      initialLocation: '/login',
      refreshListenable: notifier,
      redirect: _redirect,
      routes: _routes,
    );
  }

  String? _redirect(BuildContext context, GoRouterState state) {
    final auth = authBloc.state;
    final loc = state.matchedLocation;
    final onLogin = loc == '/login';

    // Still initialising — stay put
    if (auth is AuthInitial || auth is AuthLoading) return null;

    // Error — go to login so user can retry
    if (auth is AuthError) return onLogin ? null : '/login';

    // Not logged in → login
    if (auth is AuthUnauthenticated) return onLogin ? null : '/login';

    // Logged in → leave login page
    if (auth is AuthAuthenticated && onLogin) return '/conversations';

    return null;
  }

  List<RouteBase> get _routes => [
        GoRoute(
          path: '/login',
          pageBuilder: (_, __) => CustomTransitionPage(
            key: const ValueKey('login'),
            child: const LoginPage(),
            transitionsBuilder: (_, anim, __, child) =>
                FadeTransition(opacity: anim, child: child),
          ),
        ),
        GoRoute(
          path: '/conversations',
          pageBuilder: (_, __) => CustomTransitionPage(
            key: const ValueKey('conversations'),
            child: const ConversationsPage(),
            transitionsBuilder: (_, anim, __, child) =>
                FadeTransition(opacity: anim, child: child),
          ),
        ),
        GoRoute(
          path: '/chat/:conversationId',
          pageBuilder: (_, s) {
            final title = s.extra as String? ?? 'AI Chat';
            final convId = s.pathParameters['conversationId']!;
            return CustomTransitionPage(
              key: ValueKey('chat-$convId'),
              child: BlocProvider(
                create: (_) => di.sl<ChatBloc>(),
                child: ChatPage(
                  conversationId: convId,
                  conversationTitle: title,
                ),
              ),
              transitionsBuilder: (_, anim, __, child) => SlideTransition(
                position: Tween(
                  begin: const Offset(1, 0),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                    parent: anim, curve: Curves.easeOutCubic)),
                child: child,
              ),
            );
          },
        ),
      ];
}

class _AuthChangeNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}
