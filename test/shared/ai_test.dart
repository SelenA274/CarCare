// Shared AI infrastructure (master PRD §11 "AI component"): timeout and
// call limit (NFR-02, §14), failure mapping (FR-026, NFR-12), schema
// mapping for Firebase AI Logic, and the local simulator.
import 'dart:async';
import 'dart:io';

import 'package:car_care/shared/ai/ai_service.dart';
import 'package:car_care/shared/ai/firebase_ai_service.dart';
import 'package:car_care/shared/ai/guarded_ai_service.dart';
import 'package:car_care/shared/ai/simulated_ai_service.dart';
import 'package:car_care/shared/presentation/ai_messages.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../helpers/fake_invoices.dart';
import '../helpers/pump_app.dart';

AiRequest _request({Duration timeout = aiResponseTimeout}) => AiRequest(
  purpose: AiPurpose.assistant,
  turns: [AiTurn.user('hello')],
  timeout: timeout,
);

class _ThrowingAi implements AiService {
  _ThrowingAi(this.error);
  final Object error;
  @override
  Future<AiResponse> generate(AiRequest request) async => throw error;
}

void main() {
  group('GuardedAiService', () {
    test('passes a valid answer through', () async {
      final ai = GuardedAiService(FakeAiService(response: 'answer'));
      expect((await ai.generate(_request())).text, 'answer');
    });

    test('NFR-02: no answer within the timeout fails with timeout', () async {
      final inner = FakeAiService()..gate = Completer<void>();
      final ai = GuardedAiService(inner);
      await expectLater(
        ai.generate(_request(timeout: const Duration(milliseconds: 20))),
        throwsA(
          isA<AiException>().having(
            (e) => e.failure,
            'failure',
            AiFailure.timeout,
          ),
        ),
      );
    });

    test('an empty answer is reported as unusable', () async {
      final ai = GuardedAiService(FakeAiService(response: '  '));
      await expectLater(
        ai.generate(_request()),
        throwsA(
          isA<AiException>().having(
            (e) => e.failure,
            'failure',
            AiFailure.invalidResponse,
          ),
        ),
      );
    });

    test('G6: any unexpected error becomes an AiException', () async {
      final ai = GuardedAiService(_ThrowingAi(StateError('boom')));
      await expectLater(
        ai.generate(_request()),
        throwsA(
          isA<AiException>().having(
            (e) => e.failure,
            'failure',
            AiFailure.unknown,
          ),
        ),
      );
    });

    test('§14: requests above the limit are refused and never sent', () async {
      var now = DateTime(2026, 12, 14, 10);
      final inner = FakeAiService(response: 'ok');
      final ai = GuardedAiService(
        inner,
        maxRequests: 2,
        window: const Duration(minutes: 1),
        clock: () => now,
      );
      await ai.generate(_request());
      await ai.generate(_request());
      await expectLater(
        ai.generate(_request()),
        throwsA(
          isA<AiException>().having(
            (e) => e.failure,
            'failure',
            AiFailure.rateLimited,
          ),
        ),
      );
      expect(inner.requests, hasLength(2));

      // After the window, requests are allowed again.
      now = now.add(const Duration(minutes: 1));
      expect((await ai.generate(_request())).text, 'ok');
      expect(inner.requests, hasLength(3));
    });

    test('a failed request still counts towards the limit', () async {
      final inner = FakeAiService()..failure = AiFailure.unavailable;
      final ai = GuardedAiService(inner, maxRequests: 1);
      await expectLater(ai.generate(_request()), throwsA(isA<AiException>()));
      await expectLater(
        ai.generate(_request()),
        throwsA(
          isA<AiException>().having(
            (e) => e.failure,
            'failure',
            AiFailure.rateLimited,
          ),
        ),
      );
    });

    test('G6: 20 requests with simulated failures all end in an answer or '
        'an AiException, never another error', () async {
      final failures = [null, ...AiFailure.values];
      var outcomes = 0;
      for (var i = 0; i < 20; i++) {
        final inner = FakeAiService(response: 'ok')
          ..failure = failures[i % failures.length];
        final ai = GuardedAiService(inner);
        try {
          await ai.generate(_request());
          outcomes++;
        } on AiException {
          outcomes++;
        }
      }
      expect(outcomes, 20);
    });
  });

  group('mapFirebaseAiError', () {
    test('maps provider errors to provider-independent failures', () {
      expect(mapFirebaseAiError(const SocketException('x')), AiFailure.network);
      expect(mapFirebaseAiError(http.ClientException('x')), AiFailure.network);
      expect(mapFirebaseAiError(QuotaExceeded('x')), AiFailure.quotaExceeded);
      expect(
        mapFirebaseAiError(ServiceApiNotEnabled('projects/p')),
        AiFailure.notConfigured,
      );
      expect(mapFirebaseAiError(InvalidApiKey('x')), AiFailure.notConfigured);
      expect(mapFirebaseAiError(ServerException('x')), AiFailure.unavailable);
      expect(
        mapFirebaseAiError(UnsupportedUserLocation()),
        AiFailure.unavailable,
      );
      expect(
        mapFirebaseAiError(FirebaseAIException('Response was blocked')),
        AiFailure.blocked,
      );
      expect(
        mapFirebaseAiError(FirebaseAIException('other')),
        AiFailure.unavailable,
      );
      expect(
        mapFirebaseAiError(FirebaseAISdkException('x')),
        AiFailure.invalidResponse,
      );
      expect(mapFirebaseAiError(StateError('x')), AiFailure.unknown);
    });

    // BUG-F7-01 (docs/features/INV-invoice-scanning.md §5.2): firebase_ai fetches the
    // App Check and Auth tokens before the request without catching their
    // errors, so they arrive as plain FirebaseExceptions. Seen on the
    // emulator without DNS: reported as "unknown" instead of "no
    // connection" (INV-FR-10).
    test('BUG-F7-01: a token fetch without network is a network failure', () {
      expect(
        mapFirebaseAiError(
          FirebaseException(
            plugin: 'firebase_app_check',
            code: 'unknown',
            message:
                'Unable to resolve host "firebaseappcheck.googleapis.com": '
                'No address associated with hostname',
          ),
        ),
        AiFailure.network,
      );
      expect(
        mapFirebaseAiError(
          FirebaseAuthException(code: 'network-request-failed'),
        ),
        AiFailure.network,
      );
      expect(
        mapFirebaseAiError(
          FirebaseException(
            plugin: 'firebase_app_check',
            code: 'unknown',
            message: 'java.net.SocketTimeoutException: timeout',
          ),
        ),
        AiFailure.network,
      );
    });

    test('BUG-F7-01: App Check rejecting the app is "not set up" (no retry); '
        'App Check throttling is "unavailable"', () {
      for (final message in [
        'Error returned from API. code: 403 body: App attestation failed.',
        'The debug token is invalid.',
      ]) {
        final failure = mapFirebaseAiError(
          FirebaseException(
            plugin: 'firebase_app_check',
            code: 'unknown',
            message: message,
          ),
        );
        expect(failure, AiFailure.notConfigured, reason: message);
        expect(AiException(failure).isRetryable, isFalse);
      }
      expect(
        mapFirebaseAiError(
          ServerException('Firebase App Check token is invalid.'),
        ),
        AiFailure.notConfigured,
      );
      expect(
        mapFirebaseAiError(
          FirebaseException(
            plugin: 'firebase_app_check',
            code: 'unknown',
            message: 'Too many attempts.',
          ),
        ),
        AiFailure.unavailable,
      );
      // Other sign-in problems stay unknown.
      expect(
        mapFirebaseAiError(FirebaseAuthException(code: 'user-token-expired')),
        AiFailure.unknown,
      );
    });
  });

  group('toFirebaseSchema', () {
    test('maps every schema kind with nullability and enum values', () {
      final schema = toFirebaseSchema(
        const AiObjectSchema({
          'a': AiStringSchema(nullable: true),
          'b': AiNumberSchema(),
          'c': AiEnumSchema(['x', 'y'], nullable: true),
          'd': AiArraySchema(AiStringSchema()),
          'e': AiBooleanSchema(),
        }),
      );
      expect(schema.type, SchemaType.object);
      expect(schema.properties!['a']!.type, SchemaType.string);
      expect(schema.properties!['a']!.nullable, isTrue);
      expect(schema.properties!['b']!.type, SchemaType.number);
      expect(schema.properties!['c']!.enumValues, ['x', 'y']);
      expect(schema.properties!['d']!.type, SchemaType.array);
      expect(schema.properties!['d']!.items!.type, SchemaType.string);
      expect(schema.properties!['e']!.type, SchemaType.boolean);
    });
  });

  group('SimulatedAiService', () {
    test('answers with the responder of the request purpose', () async {
      final ai = SimulatedAiService({
        AiPurpose.assistant: (_) async => 'simulated',
      }, delay: Duration.zero);
      expect((await ai.generate(_request())).text, 'simulated');
    });

    test('a purpose without a responder is "not configured"', () async {
      final ai = SimulatedAiService({}, delay: Duration.zero);
      await expectLater(
        ai.generate(_request()),
        throwsA(
          isA<AiException>().having(
            (e) => e.failure,
            'failure',
            AiFailure.notConfigured,
          ),
        ),
      );
    });
  });

  test('every failure has a localized message in both languages', () async {
    for (final locale in const [Locale('he'), Locale('en')]) {
      final l10n = await l10nFor(locale);
      for (final failure in AiFailure.values) {
        expect(l10n.aiFailureMessage(failure), isNotEmpty);
      }
    }
    expect(const AiException(AiFailure.notConfigured).isRetryable, isFalse);
    expect(const AiException(AiFailure.timeout).isRetryable, isTrue);
  });
}
