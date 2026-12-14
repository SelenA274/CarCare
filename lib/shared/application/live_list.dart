import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/data_failure.dart';

/// A list that follows a live data stream (Firestore snapshots), with the
/// loading, loaded and error states every screen needs (NFR-12).
///
/// Data already shown stays visible after a later error; [retry] restarts
/// the stream.
class LiveList<T> extends ChangeNotifier {
  LiveList(this._source);

  final Stream<List<T>> Function() _source;

  StreamSubscription<List<T>>? _subscription;
  List<T> _items = const [];
  bool _isLoading = true;
  bool _hasData = false;
  DataFailure? _failure;
  bool _isDisposed = false;

  /// True until the first result or error arrives.
  bool get isLoading => _isLoading;

  /// Whether at least one result has arrived.
  bool get hasData => _hasData;

  /// The last failure, or `null`.
  DataFailure? get failure => _failure;

  List<T> get items => _items;

  /// Starts (or restarts) listening.
  void start() {
    _subscription?.cancel();
    _isLoading = true;
    _failure = null;
    _notify();
    _subscription = _source().listen(
      (items) {
        _items = List.unmodifiable(items);
        _isLoading = false;
        _hasData = true;
        _failure = null;
        _notify();
      },
      onError: (Object error) {
        _isLoading = false;
        _failure = error is DataException ? error.failure : DataFailure.unknown;
        _notify();
      },
    );
  }

  void retry() => start();

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
