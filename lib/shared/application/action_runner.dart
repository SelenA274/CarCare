import 'package:flutter/foundation.dart';

import '../data/data_failure.dart';

/// Runs one data action at a time (delete a record, save a reminder) with
/// busy and failure state for the screen.
///
/// [run] returns `true` only after the action completed, i.e. after the
/// server confirmed it. Calls made while an action is running are ignored
/// and return `false`, so a double tap cannot run it twice (NFR-09).
class ActionRunner extends ChangeNotifier {
  bool _isBusy = false;
  DataFailure? _failure;
  bool _isDisposed = false;

  bool get isBusy => _isBusy;

  /// The failure of the last action, or `null`.
  DataFailure? get failure => _failure;

  Future<bool> run(Future<void> Function() action) async {
    if (_isBusy) return false;
    _isBusy = true;
    _failure = null;
    _notify();
    try {
      await action();
      return true;
    } on DataException catch (e) {
      _failure = e.failure;
      return false;
    } catch (_) {
      _failure = DataFailure.unknown;
      return false;
    } finally {
      _isBusy = false;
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
