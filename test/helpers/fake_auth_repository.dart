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

  /// When set, operations wait for this completer before finishing.
  Completer<void>? gate;

  int signInCalls = 0;
  int registerCalls = 0;
  int resetCalls = 0;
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

  void _setUser(AuthUser? user) {
    _user = user;
    _controller.add(user);
  }

  Future<void> dispose() => _controller.close();
}
