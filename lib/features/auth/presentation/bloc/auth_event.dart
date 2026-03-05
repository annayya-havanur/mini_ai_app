part of 'auth_bloc.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

class AuthCheckStatusEvent extends AuthEvent {}

class AuthSignInAnonymouslyEvent extends AuthEvent {}

class AuthSignInWithGoogleEvent extends AuthEvent {}

class AuthSignInWithAppleEvent extends AuthEvent {}

class AuthSignOutEvent extends AuthEvent {}

class AuthLinkWithGoogleEvent extends AuthEvent {}

class AuthLinkWithAppleEvent extends AuthEvent {}
