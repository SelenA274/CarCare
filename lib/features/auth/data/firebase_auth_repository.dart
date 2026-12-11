import 'package:firebase_auth/firebase_auth.dart';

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

  Future<void> _run(
    AuthOperation operation,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      final failure = mapFirebaseAuthErrorCode(e.code, operation);
      if (failure != null) throw AuthException(failure);
    } on FirebaseException catch (e) {
      throw AuthException(
        mapFirebaseAuthErrorCode(e.code, operation) ?? AuthFailure.unknown,
      );
    }
  }
}
