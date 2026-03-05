import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/utils/rate_limiter.dart';

import 'features/auth/data/datasources/auth_local_datasource.dart';
import 'features/auth/data/datasources/auth_remote_datasource.dart';
import 'features/auth/data/datasources/user_remote_datasource.dart';
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/domain/usecases/auth_usecases.dart';
import 'features/auth/domain/usecases/save_user_usecase.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';

import 'features/conversations/data/datasources/conversations_local_datasource.dart';
import 'features/conversations/data/datasources/conversations_remote_datasource.dart';
import 'features/conversations/data/repositories/conversations_repository_impl.dart';
import 'features/conversations/domain/repositories/conversations_repository.dart';
import 'features/conversations/domain/usecases/conversations_usecases.dart';
import 'features/conversations/presentation/bloc/conversations_bloc.dart';

import 'features/chat/data/datasources/chat_local_datasource.dart';
import 'features/chat/data/datasources/chat_remote_datasource.dart';
import 'features/chat/data/repositories/chat_repository_impl.dart';
import 'features/chat/domain/repositories/chat_repository.dart';
import 'features/chat/domain/usecases/chat_usecases.dart';
import 'features/chat/presentation/bloc/chat_bloc.dart';

final sl = GetIt.instance;

Future<void> init() async {
  // ── External ──────────────────────────────────────────────────────────────
  final prefs = await SharedPreferences.getInstance();
  sl.registerLazySingleton(() => prefs);
  sl.registerLazySingleton(() => FirebaseAuth.instance);
  sl.registerLazySingleton(() => FirebaseFirestore.instance);
  sl.registerLazySingleton(() => GoogleSignIn());
  sl.registerLazySingleton(
      () => RateLimiter(maxRequests: 10, window: const Duration(minutes: 1)));

  // ── Auth ──────────────────────────────────────────────────────────────────
  sl.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSourceImpl(firebaseAuth: sl(), googleSignIn: sl()),
  );
  sl.registerLazySingleton<AuthLocalDataSource>(
    () => AuthLocalDataSourceImpl(prefs: sl()),
  );
  sl.registerLazySingleton<UserRemoteDataSource>(
    () => UserRemoteDataSourceImpl(firestore: sl()),
  );
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(remote: sl(), local: sl(), userRemote: sl()),
  );

  sl.registerLazySingleton(() => SignInAnonymouslyUseCase(sl()));
  sl.registerLazySingleton(() => SignInWithGoogleUseCase(sl()));
  sl.registerLazySingleton(() => SignInWithAppleUseCase(sl()));
  sl.registerLazySingleton(() => SignOutUseCase(sl()));
  sl.registerLazySingleton(() => GetAuthUserUseCase(sl()));
  sl.registerLazySingleton(() => LinkWithGoogleUseCase(sl()));
  sl.registerLazySingleton(() => LinkWithAppleUseCase(sl()));
  sl.registerLazySingleton(() => SaveUserUseCase(sl()));

  sl.registerFactory(() => AuthBloc(
        signInAnonymously: sl(),
        signInWithGoogle: sl(),
        signInWithApple: sl(),
        signOut: sl(),
        getAuthUser: sl(),
        linkWithGoogle: sl(),
        linkWithApple: sl(),
      ));

  // ── Conversations ─────────────────────────────────────────────────────────
  sl.registerLazySingleton<ConversationsRemoteDataSource>(
    () => ConversationsRemoteDataSourceImpl(firestore: sl()),
  );
  sl.registerLazySingleton<ConversationsLocalDataSource>(
    () => ConversationsLocalDataSourceImpl(prefs: sl()),
  );
  sl.registerLazySingleton<ConversationsRepository>(
    () => ConversationsRepositoryImpl(remote: sl(), local: sl()),
  );

  sl.registerLazySingleton(() => WatchConversationsUseCase(sl()));
  sl.registerLazySingleton(() => CreateConversationUseCase(sl()));
  sl.registerLazySingleton(() => DeleteConversationUseCase(sl()));
  sl.registerLazySingleton(() => RenameConversationUseCase(sl()));

  sl.registerFactory(() => ConversationsBloc(
        watchConversations: sl(),
        createConversation: sl(),
        deleteConversation: sl(),
        renameConversation: sl(),
      ));

  // ── Chat ──────────────────────────────────────────────────────────────────
  sl.registerLazySingleton<ChatRemoteDataSource>(
    () => ChatRemoteDataSourceImpl(firestore: sl(), rateLimiter: sl()),
  );
  sl.registerLazySingleton<ChatLocalDataSource>(
    () => ChatLocalDataSourceImpl(prefs: sl()),
  );
  sl.registerLazySingleton<ChatRepository>(
    () => ChatRepositoryImpl(remote: sl(), local: sl()),
  );

  sl.registerLazySingleton(() => SendMessageUseCase(sl()));
  sl.registerLazySingleton(() => GetMessagesUseCase(sl()));
  sl.registerLazySingleton(() => RetryMessageUseCase(sl()));

  sl.registerFactory(() => ChatBloc(
        sendMessage: sl(),
        getMessages: sl(),
        retryMessage: sl(),
        chatRepository: sl(),
      ));
}
