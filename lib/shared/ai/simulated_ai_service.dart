import 'ai_service.dart';

/// Produces the answer for one request of a given purpose.
typedef AiResponder = Future<String> Function(AiRequest request);

/// A local stand-in for the AI service, for debug runs against the local
/// emulators (there is no emulator for Firebase AI Logic) and for tests.
///
/// It never contacts any server. Each feature registers a responder for
/// its [AiPurpose]; a purpose without one fails with
/// [AiFailure.notConfigured]. [delay] simulates the service's latency
/// (NFR-02 loading state).
class SimulatedAiService implements AiService {
  SimulatedAiService(
    this._responders, {
    this.delay = const Duration(milliseconds: 1500),
  });

  final Map<AiPurpose, AiResponder> _responders;
  final Duration delay;

  @override
  Future<AiResponse> generate(AiRequest request) async {
    final responder = _responders[request.purpose];
    if (responder == null) throw const AiException(AiFailure.notConfigured);
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return AiResponse(await responder(request));
  }
}
