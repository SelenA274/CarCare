import 'package:flutter/foundation.dart';

import '../domain/auth_failure.dart';
import '../domain/auth_repository.dart';

/// State and action for signing out (PRD FR-004).
///
/// Navigation is not handled here: after a successful sign-out the auth
/// gate reacts to the signed-out state and shows SCR-01.
class SignOutController extends ChangeNotifier {
  SignOutController(this._repository);

  final AuthRepository _repository;

  bool _isSigningOut = false;
  AuthFailure? _failure;
  bool _isDisposed = false;

  /// True while the request is in flight.
  bool get isSigningOut => _isSigningOut;

  /// The last failure, or `null`.
  AuthFailure? get failure => _failure;

  /// Signs out. Returns `true` on success.
  ///
  /// Calls made while a sign-out is already running are ignored (NFR-09).
  Future<bool> signOut() async {
    if (_isSigningOut) return false;
    _isSigningOut = true;
    _failure = null;
    _notify();

    try {
      await _repository.signOut();
      return true;
    } on AuthException catch (e) {
      _failure = e.failure;
      return false;
    } catch (_) {
      _failure = AuthFailure.unknown;
      return false;
    } finally {
      _isSigningOut = false;
      // The dashboard is usually disposed already once the gate switched.
      _notify();
    }
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
