import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import 'ai_service.dart';

/// Wraps any [AiService] with the rules every AI feature shares:
///
/// * NFR-02: a request without an answer within [AiRequest.timeout] fails
///   with [AiFailure.timeout] (it can be retried).
/// * Master PRD §14 ("limit AI calls", free tier): at most
///   [maxRequests] requests per [window] from this app; more fail at once
///   with [AiFailure.rateLimited] and are never sent.
/// * NFR-08 / G6: any unexpected error becomes an [AiException], so an AI
///   failure never crashes a screen.
/// * NFR-05: debug logs name the purpose and the failure only, never
///   request or response content.
class GuardedAiService implements AiService {
  GuardedAiService(
    this._inner, {
    this.maxRequests = defaultMaxRequests,
    this.window = defaultWindow,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const int defaultMaxRequests = 10;
  static const Duration defaultWindow = Duration(minutes: 1);

  final AiService _inner;
  final int maxRequests;
  final Duration window;
  final DateTime Function() _clock;

  /// Start times of the requests within the current window.
  final Queue<DateTime> _recent = Queue();

  @override
  Future<AiResponse> generate(AiRequest request) async {
    final now = _clock();
    while (_recent.isNotEmpty && now.difference(_recent.first) >= window) {
      _recent.removeFirst();
    }
    if (_recent.length >= maxRequests) {
      _log(request.purpose, AiFailure.rateLimited);
      throw const AiException(AiFailure.rateLimited);
    }
    _recent.addLast(now);

    try {
      final response = await _inner
          .generate(request)
          .timeout(request.timeout);
      if (response.text.trim().isEmpty) {
        throw const AiException(AiFailure.invalidResponse);
      }
      return response;
    } on AiException catch (e) {
      _log(request.purpose, e.failure);
      rethrow;
    } on TimeoutException {
      _log(request.purpose, AiFailure.timeout);
      throw const AiException(AiFailure.timeout);
    } catch (e) {
      _log(request.purpose, AiFailure.unknown, e.runtimeType);
      throw const AiException(AiFailure.unknown);
    }
  }

  static void _log(AiPurpose purpose, AiFailure failure, [Type? type]) {
    if (!kDebugMode) return;
    debugPrint(
      '[CarCare][ai] ${purpose.name} failed: ${failure.name}'
      '${type == null ? '' : ' ($type)'}',
    );
  }
}
