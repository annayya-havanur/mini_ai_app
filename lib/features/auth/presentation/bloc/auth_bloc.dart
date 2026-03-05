import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

import '../../domain/entities/user_entity.dart';
import '../../domain/usecases/auth_usecases.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final SignInAnonymouslyUseCase signInAnonymously;
  final SignInWithGoogleUseCase signInWithGoogle;
  final SignInWithAppleUseCase signInWithApple;
  final SignOutUseCase signOut;
  final GetAuthUserUseCase getAuthUser;
  final LinkWithGoogleUseCase linkWithGoogle;
  final LinkWithAppleUseCase linkWithApple;

  AuthBloc({
    required this.signInAnonymously,
    required this.signInWithGoogle,
    required this.signInWithApple,
    required this.signOut,
    required this.getAuthUser,
    required this.linkWithGoogle,
    required this.linkWithApple,
  }) : super(AuthInitial()) {
    on<AuthCheckStatusEvent>(_onCheckStatus);
    on<AuthSignInAnonymouslyEvent>(_onSignInAnonymously);
    on<AuthSignInWithGoogleEvent>(_onSignInWithGoogle);
    on<AuthSignInWithAppleEvent>(_onSignInWithApple);
    on<AuthSignOutEvent>(_onSignOut);
    on<AuthLinkWithGoogleEvent>(_onLinkWithGoogle);
    on<AuthLinkWithAppleEvent>(_onLinkWithApple);
  }

  Future<void> _onCheckStatus(
      AuthCheckStatusEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    final result = await getAuthUser();
    result.fold(
      (failure) => emit(AuthUnauthenticated()),
      (user) => user != null
          ? emit(AuthAuthenticated(user))
          : emit(AuthUnauthenticated()),
    );
  }

  Future<void> _onSignInAnonymously(
      AuthSignInAnonymouslyEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    final result = await signInAnonymously();
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (user) => emit(AuthAuthenticated(user)),
    );
  }

  Future<void> _onSignInWithGoogle(
      AuthSignInWithGoogleEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    final result = await signInWithGoogle();
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (user) => emit(AuthAuthenticated(user)),
    );
  }

  Future<void> _onSignInWithApple(
      AuthSignInWithAppleEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    final result = await signInWithApple();
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (user) => emit(AuthAuthenticated(user)),
    );
  }

  Future<void> _onSignOut(
      AuthSignOutEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    final result = await signOut();
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (_) => emit(AuthUnauthenticated()),
    );
  }

  Future<void> _onLinkWithGoogle(
      AuthLinkWithGoogleEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    final result = await linkWithGoogle();
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (user) => emit(AuthAuthenticated(user)),
    );
  }

  Future<void> _onLinkWithApple(
      AuthLinkWithAppleEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    final result = await linkWithApple();
    result.fold(
      (failure) => emit(AuthError(failure.message)),
      (user) => emit(AuthAuthenticated(user)),
    );
  }
}
