import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/conversations/presentation/bloc/conversations_bloc.dart';
import 'firebase_options.dart';
import 'injection_container.dart' as di;
import 'router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  // ── Load .env ─────────────────────────────────────────────────────────────
  // .env is bundled as a Flutter asset (see pubspec.yaml).
  // In debug mode we print a warning if it fails so it's never silent.
  try {
    await dotenv.load(fileName: '.env');
    if (kDebugMode) {
      final key = dotenv.maybeGet('OPENAI_API_KEY') ?? '';
      if (key.isEmpty || key == 'your_openai_api_key_here') {
        debugPrint('⚠️  OPENAI_API_KEY not set — using built-in simulation');
      } else {
        debugPrint('✅  OPENAI_API_KEY loaded (${key.substring(0, 10)}…)');
      }
    }
  } catch (e) {
    if (kDebugMode) debugPrint('⚠️  .env load failed: $e');
  }

  // ── Firebase ──────────────────────────────────────────────────────────────
  // Guard prevents "duplicate app" error on Flutter hot restart
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  await di.init();
  runApp(const MiniAiChatApp());
}

class MiniAiChatApp extends StatefulWidget {
  const MiniAiChatApp({super.key});

  @override
  State<MiniAiChatApp> createState() => _MiniAiChatAppState();
}

class _MiniAiChatAppState extends State<MiniAiChatApp> {
  late final AuthBloc _authBloc;
  late final ConversationsBloc _conversationsBloc;
  late final AppRouter _appRouter;

  @override
  void initState() {
    super.initState();
    _authBloc = di.sl<AuthBloc>()..add(AuthCheckStatusEvent());
    _conversationsBloc = di.sl<ConversationsBloc>();
    _appRouter = AppRouter(authBloc: _authBloc);
  }

  @override
  void dispose() {
    _authBloc.close();
    _conversationsBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: _authBloc),
        BlocProvider<ConversationsBloc>.value(value: _conversationsBloc),
      ],
      child: BlocListener<AuthBloc, AuthState>(
        bloc: _authBloc,
        listener: (context, state) {
          if (state is AuthAuthenticated) {
            _conversationsBloc
                .add(LoadConversationsEvent(state.user.uid));
          }
        },
        child: MaterialApp.router(
          title: 'Mini AI Chat',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.system,
          routerConfig: _appRouter.router,
        ),
      ),
    );
  }
}
