import 'package:flutter/foundation.dart';

import '../domain/auth_failure.dart';
import '../domain/auth_repository.dart';

/// The two modes of SCR-01 (W-01 tabs).
enum AuthMode { signIn, register }

/// State and actions for the SCR-01 sign-in / registration form.
///
/// Holds no widgets and no Firebase types, so it is unit-testable with a
/// fake [AuthRepository].
class AuthFormController extends ChangeNotifier {
  AuthFormController(this._repository);

  final AuthRepository _repository;

  AuthMode _mode = AuthMode.signIn;
  bool _isSubmitting = false;
  AuthFailure? _failure;
  bool _isDisposed = false;

  AuthMode get mode => _mode;

  /// True while a request is in flight (PRD NFR-12 loading state).
  bool get isSubmitting => _isSubmitting;

  /// The last server-side failure, or `null`.
  AuthFailure? get failure => _failure;

  void setMode(AuthMode mode) {
    if (_isSubmitting || mode == _mode) return;
    _mode = mode;
    _failure = null;
    notifyListeners();
  }

  /// Clears a shown failure, for example when the user edits a field.
  void clearFailure() {
    if (_failure == null) return;
    _failure = null;
    notifyListeners();
  }

  /// Signs in or registers depending on [mode].
  ///
  /// Returns `true` on success. Calls made while a request is already in
  /// flight are ignored, so a double tap cannot create two requests
  /// (PRD NFR-09). On success the auth gate navigates; this controller does
  /// not.
  Future<bool> submit({required String email, required String password}) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _failure = null;
    notifyListeners();

    try {
      switch (_mode) {
        case AuthMode.signIn:
          await _repository.signIn(email: email, password: password);
        case AuthMode.register:
          await _repository.register(email: email, password: password);
      }
      return true;
    } on AuthException catch (e) {
      _failure = e.failure;
      return false;
    } catch (_) {
      // Any unexpected error is shown as a generic, retryable failure
      // instead of crashing the app (PRD FR-032, NFR-12).
      _failure = AuthFailure.unknown;
      return false;
    } finally {
      _isSubmitting = false;
      // The screen may be disposed already if the auth gate navigated away.
      if (!_isDisposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
