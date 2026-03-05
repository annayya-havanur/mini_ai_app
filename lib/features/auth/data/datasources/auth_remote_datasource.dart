import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../../../core/errors/exceptions.dart';
import 'user_model.dart';

abstract class AuthRemoteDataSource {
  Future<UserModel> signInAnonymously();
  Future<UserModel> signInWithGoogle();
  Future<UserModel> signInWithApple();
  Future<UserModel> linkWithGoogle();
  Future<UserModel> linkWithApple();
  Future<void> signOut();
  UserModel? getCurrentUser();
  Stream<UserModel?> get authStateChanges;
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final FirebaseAuth firebaseAuth;
  final GoogleSignIn googleSignIn;

  AuthRemoteDataSourceImpl({
    required this.firebaseAuth,
    required this.googleSignIn,
  });

  // ── Anonymous ────────────────────────────────────────────────────────────

  @override
  Future<UserModel> signInAnonymously() async {
    try {
      final cred = await firebaseAuth.signInAnonymously();
      return UserModel.fromFirebaseUser(cred.user!);
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.message ?? 'Anonymous sign-in failed');
    } catch (e) {
      throw AuthException(e.toString());
    }
  }

  // ── Google ───────────────────────────────────────────────────────────────

  @override
  Future<UserModel> signInWithGoogle() async {
    try {
      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        throw const AuthException('Google sign-in cancelled');
      }
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final cred = await firebaseAuth.signInWithCredential(credential);
      return UserModel.fromFirebaseUser(cred.user!);
    } on FirebaseAuthException catch (e) {
      throw AuthException(e.message ?? 'Google sign-in failed');
    } on AuthException {
      rethrow;
    } on PlatformException catch (e) {
      throw AuthException(e.message ?? 'Google sign-in failed (platform error)');
    } catch (e) {
      throw AuthException(e.toString());
    }
  }

  // ── Apple ────────────────────────────────────────────────────────────────

  @override
  Future<UserModel> signInWithApple() async {
    // isAvailable() → true on iOS 13+ real devices; false on simulators
    final available = await SignInWithApple.isAvailable();
    if (!available) {
      throw const AuthException(
        'Apple Sign-In is not available on this device.\n\n'
        'Requirements:\n'
        '• Real iPhone or iPad (iOS 13+)\n'
        '• "Sign In with Apple" capability in Xcode\n'
        '• Apple provider enabled in Firebase Console',
      );
    }

    try {
      final rawNonce = _generateNonce();
      final nonce = _sha256ofString(rawNonce);

      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: nonce,
      );

      final oauthCredential = OAuthProvider('apple.com').credential(
        idToken: appleCredential.identityToken,
        rawNonce: rawNonce,
      );

      final cred = await firebaseAuth.signInWithCredential(oauthCredential);
      return UserModel.fromFirebaseUser(cred.user!);

    } on SignInWithAppleAuthorizationException catch (e) {
      switch (e.code) {
        case AuthorizationErrorCode.canceled:
          throw const AuthException('Apple sign-in cancelled');
        case AuthorizationErrorCode.unknown:
          // Error 1000 — most common causes:
          // 1. App ID in Apple Developer Portal doesn't have "Sign In with Apple" enabled
          // 2. Firebase Console Apple provider .p8 key / Team ID / Key ID is wrong
          // 3. Bundle ID mismatch between Xcode, Firebase, and Apple Developer Portal
          throw const AuthException(
            'Apple Sign-In configuration error (1000).\n\n'
            'Fix checklist:\n'
            '① Apple Developer Portal → Identifiers → your App ID\n'
            '   → Enable "Sign In with Apple"\n\n'
            '② Firebase Console → Auth → Apple provider\n'
            '   → Verify Team ID, Key ID, and .p8 file are correct\n\n'
            '③ Confirm Bundle ID matches in:\n'
            '   Xcode / Firebase / Apple Developer Portal',
          );
        case AuthorizationErrorCode.failed:
          throw const AuthException(
              'Apple Sign-In failed. Please try again.');
        case AuthorizationErrorCode.invalidResponse:
          throw const AuthException(
              'Apple returned an invalid response. Please try again.');
        case AuthorizationErrorCode.notHandled:
          throw const AuthException(
              'Apple Sign-In request was not handled. Please try again.');
        default:
          throw AuthException('Apple sign-in error: ${e.message}');
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'invalid-credential') {
        throw const AuthException(
          'Apple credential rejected by Firebase.\n'
          'Check that your Apple .p8 key and Team ID in Firebase Console are correct.',
        );
      }
      throw AuthException(e.message ?? 'Apple sign-in failed');
    } on PlatformException catch (e) {
      throw AuthException(
        e.message ??
            'Apple Sign-In platform error.\n'
                'Ensure "Sign In with Apple" is added in Xcode → Signing & Capabilities.',
      );
    } catch (e) {
      throw AuthException('Apple sign-in error: $e');
    }
  }

  // ── Link with Google ─────────────────────────────────────────────────────

  @override
  Future<UserModel> linkWithGoogle() async {
    try {
      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        throw const AuthException('Google sign-in cancelled');
      }
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      try {
        final cred =
            await firebaseAuth.currentUser!.linkWithCredential(credential);
        return UserModel.fromFirebaseUser(cred.user!);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'credential-already-in-use' && e.credential != null) {
          // Already linked — just sign in with that credential
          final cred =
              await firebaseAuth.signInWithCredential(e.credential!);
          return UserModel.fromFirebaseUser(cred.user!);
        }
        throw AuthException(e.message ?? 'Failed to link Google account');
      }
    } on PlatformException catch (e) {
      throw AuthException(e.message ?? 'Google link failed (platform error)');
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException(e.toString());
    }
  }

  // ── Link with Apple ──────────────────────────────────────────────────────

  @override
  Future<UserModel> linkWithApple() async {
    final available = await SignInWithApple.isAvailable();
    if (!available) {
      throw const AuthException(
          'Apple Sign-In is not available on this device.');
    }

    try {
      final rawNonce = _generateNonce();
      final nonce = _sha256ofString(rawNonce);

      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: nonce,
      );

      final oauthCredential = OAuthProvider('apple.com').credential(
        idToken: appleCredential.identityToken,
        rawNonce: rawNonce,
      );

      try {
        final cred = await firebaseAuth.currentUser!
            .linkWithCredential(oauthCredential);
        return UserModel.fromFirebaseUser(cred.user!);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'credential-already-in-use' && e.credential != null) {
          final cred =
              await firebaseAuth.signInWithCredential(e.credential!);
          return UserModel.fromFirebaseUser(cred.user!);
        }
        if (e.code == 'invalid-credential') {
          throw const AuthException(
            'Apple credential rejected by Firebase.\n'
            'Check your Apple .p8 key and Team ID in Firebase Console.',
          );
        }
        throw AuthException(e.message ?? 'Failed to link Apple account');
      }
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        throw const AuthException('Apple sign-in cancelled');
      }
      if (e.code == AuthorizationErrorCode.unknown) {
        throw const AuthException(
          'Apple Sign-In configuration error (1000).\n'
          'Check your Apple Developer Portal and Firebase Console setup.',
        );
      }
      throw AuthException('Apple sign-in error: ${e.message}');
    } on PlatformException catch (e) {
      throw AuthException(e.message ?? 'Apple link failed (platform error)');
    } catch (e) {
      throw AuthException(e.toString());
    }
  }

  // ── Sign out ─────────────────────────────────────────────────────────────

  @override
  Future<void> signOut() async {
    await Future.wait([
      firebaseAuth.signOut(),
      googleSignIn.signOut(),
    ]);
  }

  // ── Current user ─────────────────────────────────────────────────────────

  @override
  UserModel? getCurrentUser() {
    final user = firebaseAuth.currentUser;
    return user != null ? UserModel.fromFirebaseUser(user) : null;
  }

  @override
  Stream<UserModel?> get authStateChanges =>
      firebaseAuth.authStateChanges().map(
            (u) => u != null ? UserModel.fromFirebaseUser(u) : null,
          );

  // ── Crypto helpers ────────────────────────────────────────────────────────

  String _generateNonce([int length = 32]) {
    const chars =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final rng = Random.secure();
    return List.generate(
        length, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  String _sha256ofString(String input) {
    return sha256.convert(utf8.encode(input)).toString();
  }
}
