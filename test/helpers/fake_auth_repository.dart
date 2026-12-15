import 'dart:async';

import 'package:car_care/features/auth/domain/auth_failure.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';

/// In-memory [AuthRepository] for unit and widget tests.
///
/// Each operation can be made to fail with a given [AuthFailure], or to wait
/// on a [Completer] so loading states can be observed.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthUser? initialUser}) : _user = initialUser;

  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();
  AuthUser? _user;

  /// Emails that already have an account.
  final Set<String> registeredEmails = {};

  AuthFailure? signInFailure;
  AuthFailure? registerFailure;
  AuthFailure? resetFailure;
  AuthFailure? signOutFailure;

  /// When set, operations wait for this completer before finishing.
  Completer<void>? gate;

  int signInCalls = 0;
  int registerCalls = 0;
  int resetCalls = 0;
  int signOutCalls = 0;
  String? lastResetLanguageCode;

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield _user;
    yield* _controller.stream;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    signInCalls++;
    await gate?.future;
    if (signInFailure != null) throw AuthException(signInFailure!);
    _setUser(AuthUser(uid: 'uid-$email'));
  }

  @override
  Future<void> register({
    required String email,
    required String password,
  }) async {
    registerCalls++;
    await gate?.future;
    if (registerFailure != null) throw AuthException(registerFailure!);
    if (!registeredEmails.add(email)) {
      throw const AuthException(AuthFailure.emailAlreadyInUse);
    }
    _setUser(AuthUser(uid: 'uid-$email'));
  }

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    required String languageCode,
  }) async {
    resetCalls++;
    lastResetLanguageCode = languageCode;
    await gate?.future;
    if (resetFailure != null) throw AuthException(resetFailure!);
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    await gate?.future;
    if (signOutFailure != null) throw AuthException(signOutFailure!);
    _setUser(null);
  }

  /// The signed-in account, if any.
  /// Account settings (FR-004 / FR-005).
  String? email = 'owner@example.com';
  String? displayName;
  String password = 'secret1';
  AuthFailure? updateNameFailure;
  AuthFailure? deleteFailure;
  int reauthenticateCalls = 0;
  int deleteCalls = 0;

  @override
  AccountProfile? currentProfile() => _user == null
      ? null
      : AccountProfile(email: email, displayName: displayName);

  @override
  Future<void> updateDisplayName(String displayName) async {
    await gate?.future;
    if (updateNameFailure != null) throw AuthException(updateNameFailure!);
    this.displayName = displayName.trim();
  }

  @override
  Future<void> reauthenticate({required String password}) async {
    reauthenticateCalls++;
    await gate?.future;
    if (password != this.password) {
      throw const AuthException(AuthFailure.invalidCredentials);
    }
  }

  @override
  Future<void> deleteAccount() async {
    deleteCalls++;
    await gate?.future;
    if (deleteFailure != null) throw AuthException(deleteFailure!);
    _setUser(null);
  }

  AuthUser? get currentUser => _user;

  void _setUser(AuthUser? user) {
    _user = user;
    _controller.add(user);
  }

  Future<void> dispose() => _controller.close();
}
