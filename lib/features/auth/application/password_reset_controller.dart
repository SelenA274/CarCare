import 'package:flutter/foundation.dart';

import '../domain/auth_failure.dart';
import '../domain/auth_repository.dart';

enum PasswordResetStatus { idle, sending, sent }

/// State and actions for the password-reset flow (PRD FR-003, US-01 AC-4).
class PasswordResetController extends ChangeNotifier {
  PasswordResetController(this._repository);

  final AuthRepository _repository;

  PasswordResetStatus _status = PasswordResetStatus.idle;
  AuthFailure? _failure;
  bool _isDisposed = false;

  PasswordResetStatus get status => _status;
  AuthFailure? get failure => _failure;

  /// Clears a shown failure, for example when the user edits the email.
  void clearFailure() {
    if (_failure == null) return;
    _failure = null;
    notifyListeners();
  }

  /// Requests a reset email. The result is the same whether or not an
  /// account exists, so the confirmation is neutral (US-01 AC-4).
  Future<void> send({
    required String email,
    required String languageCode,
  }) async {
    if (_status == PasswordResetStatus.sending) return;
    _status = PasswordResetStatus.sending;
    _failure = null;
    notifyListeners();

    try {
      await _repository.sendPasswordResetEmail(
        email: email,
        languageCode: languageCode,
      );
      _status = PasswordResetStatus.sent;
    } on AuthException catch (e) {
      _failure = e.failure;
      _status = PasswordResetStatus.idle;
    } catch (_) {
      _failure = AuthFailure.unknown;
      _status = PasswordResetStatus.idle;
    } finally {
      if (!_isDisposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
