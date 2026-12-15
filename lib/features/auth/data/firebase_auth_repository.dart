import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../domain/auth_failure.dart';
import '../domain/auth_repository.dart';
import 'firebase_auth_error_mapper.dart';

/// [AuthRepository] backed by Firebase Authentication (email/password).
///
/// Passwords are passed straight to Firebase over TLS and are never stored,
/// logged or written to Firestore (PRD NFR-04, NFR-05).
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({FirebaseAuth? firebaseAuth})
    : _auth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  Stream<AuthUser?> authStateChanges() => _auth.authStateChanges().map(
    (user) => user == null ? null : AuthUser(uid: user.uid),
  );

  @override
  Future<void> signIn({required String email, required String password}) =>
      _run(
        AuthOperation.signIn,
        () => _auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        ),
      );

  @override
  Future<void> register({required String email, required String password}) =>
      _run(
        AuthOperation.register,
        () => _auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        ),
      );

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    required String languageCode,
  }) => _run(AuthOperation.passwordReset, () async {
    // Localizes the reset email and Firebase's hosted reset page.
    await _auth.setLanguageCode(languageCode);
    await _auth.sendPasswordResetEmail(email: email.trim());
  });

  @override
  Future<void> signOut() async {
    // Clears the cached session only; the account is not deleted. Sign-out
    // is local and needs no network, so any failure is reported as a
    // generic, retryable error (the sign-in error mapping is not involved).
    try {
      await _auth.signOut();
    } on FirebaseException {
      throw const AuthException(AuthFailure.unknown);
    }
  }

  @override
  AccountProfile? currentProfile() {
    final user = _auth.currentUser;
    if (user == null) return null;
    return AccountProfile(email: user.email, displayName: user.displayName);
  }

  @override
  Future<void> updateDisplayName(String displayName) =>
      _run(AuthOperation.account, () async {
        final user = _requireUser();
        await user.updateDisplayName(displayName.trim());
        await user.reload();
      });

  @override
  Future<void> reauthenticate({required String password}) =>
      _run(AuthOperation.signIn, () async {
        final user = _requireUser();
        final email = user.email;
        if (email == null) {
          throw const AuthException(AuthFailure.unknown);
        }
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: email, password: password),
        );
      });

  @override
  Future<void> deleteAccount() =>
      _run(AuthOperation.account, () => _requireUser().delete());

  User _requireUser() {
    final user = _auth.currentUser;
    if (user == null) throw const AuthException(AuthFailure.unknown);
    return user;
  }

  Future<void> _run(
    AuthOperation operation,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      _logFailure(operation, e);
      final failure = mapFirebaseAuthErrorCode(e.code, operation);
      if (failure != null) throw AuthException(failure);
    } on FirebaseException catch (e) {
      _logFailure(operation, e);
      throw AuthException(
        mapFirebaseAuthErrorCode(e.code, operation) ?? AuthFailure.unknown,
      );
    }
  }

  /// Debug builds only: records the raw Firebase code and message, which the
  /// UI deliberately replaces with a friendly text. Never logs the email or
  /// password. Release builds log nothing.
  static void _logFailure(AuthOperation operation, FirebaseException e) {
    if (!kDebugMode) return;
    debugPrint(
      '[CarCare][auth] ${operation.name} failed: '
      'code=${e.code} message=${e.message}',
    );
  }
}
