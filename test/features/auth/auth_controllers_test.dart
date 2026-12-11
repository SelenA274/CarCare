// Traceability: PRD FR-001, FR-002, FR-003, FR-032, NFR-09 (no double
// submit), NFR-12 (loading / error states).
import 'dart:async';

import 'package:car_care/features/auth/application/auth_form_controller.dart';
import 'package:car_care/features/auth/application/password_reset_controller.dart';
import 'package:car_care/features/auth/domain/auth_failure.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';

void main() {
  late FakeAuthRepository repository;

  setUp(() => repository = FakeAuthRepository());
  tearDown(() => repository.dispose());

  group('AuthFormController', () {
    test('starts in sign-in mode with no failure and not submitting', () {
      final controller = AuthFormController(repository);
      expect(controller.mode, AuthMode.signIn);
      expect(controller.isSubmitting, isFalse);
      expect(controller.failure, isNull);
    });

    test(
      'sign-in success calls the repository once and returns true',
      () async {
        final controller = AuthFormController(repository);
        final ok = await controller.submit(
          email: 'a@b.co',
          password: 'secret1',
        );
        expect(ok, isTrue);
        expect(repository.signInCalls, 1);
        expect(repository.registerCalls, 0);
        expect(controller.failure, isNull);
      },
    );

    test('register mode calls register (FR-001)', () async {
      final controller = AuthFormController(repository)
        ..setMode(AuthMode.register);
      expect(
        await controller.submit(email: 'a@b.co', password: 'secret1'),
        isTrue,
      );
      expect(repository.registerCalls, 1);
    });

    test('exposes isSubmitting while the request is in flight', () async {
      repository.gate = Completer<void>();
      final controller = AuthFormController(repository);
      final future = controller.submit(email: 'a@b.co', password: 'secret1');
      expect(controller.isSubmitting, isTrue);
      repository.gate!.complete();
      await future;
      expect(controller.isSubmitting, isFalse);
    });

    test('ignores a second submit while one is in flight (NFR-09)', () async {
      repository.gate = Completer<void>();
      final controller = AuthFormController(repository)
        ..setMode(AuthMode.register);
      final first = controller.submit(email: 'a@b.co', password: 'secret1');
      final second = await controller.submit(
        email: 'a@b.co',
        password: 'secret1',
      );
      repository.gate!.complete();
      await first;
      expect(second, isFalse);
      expect(repository.registerCalls, 1);
    });

    test('duplicate registration surfaces emailAlreadyInUse (AC-2)', () async {
      repository.registeredEmails.add('a@b.co');
      final controller = AuthFormController(repository)
        ..setMode(AuthMode.register);
      expect(
        await controller.submit(email: 'a@b.co', password: 'secret1'),
        isFalse,
      );
      expect(controller.failure, AuthFailure.emailAlreadyInUse);
    });

    test('wrong credentials surface the generic failure (AC-3)', () async {
      repository.signInFailure = AuthFailure.invalidCredentials;
      final controller = AuthFormController(repository);
      await controller.submit(email: 'a@b.co', password: 'x');
      expect(controller.failure, AuthFailure.invalidCredentials);
      expect(controller.isSubmitting, isFalse);
    });

    test('network failure surfaces network (AC-6)', () async {
      repository.signInFailure = AuthFailure.network;
      final controller = AuthFormController(repository);
      await controller.submit(email: 'a@b.co', password: 'x');
      expect(controller.failure, AuthFailure.network);
    });

    test('switching mode or clearing removes a shown failure', () async {
      repository.signInFailure = AuthFailure.network;
      final controller = AuthFormController(repository);
      await controller.submit(email: 'a@b.co', password: 'x');
      controller.clearFailure();
      expect(controller.failure, isNull);

      await controller.submit(email: 'a@b.co', password: 'x');
      controller.setMode(AuthMode.register);
      expect(controller.failure, isNull);
      expect(controller.mode, AuthMode.register);
    });

    test('mode cannot change while submitting', () async {
      repository.gate = Completer<void>();
      final controller = AuthFormController(repository);
      final future = controller.submit(email: 'a@b.co', password: 'x');
      controller.setMode(AuthMode.register);
      expect(controller.mode, AuthMode.signIn);
      repository.gate!.complete();
      await future;
    });

    test('does not throw if disposed while a request is in flight', () async {
      repository.gate = Completer<void>();
      final controller = AuthFormController(repository);
      final future = controller.submit(email: 'a@b.co', password: 'x');
      controller.dispose();
      repository.gate!.complete();
      expect(await future, isTrue);
    });
  });

  group('PasswordResetController', () {
    test('goes idle -> sending -> sent and passes the language code', () async {
      repository.gate = Completer<void>();
      final controller = PasswordResetController(repository);
      expect(controller.status, PasswordResetStatus.idle);
      final future = controller.send(email: 'a@b.co', languageCode: 'he');
      expect(controller.status, PasswordResetStatus.sending);
      repository.gate!.complete();
      await future;
      expect(controller.status, PasswordResetStatus.sent);
      expect(repository.lastResetLanguageCode, 'he');
    });

    test('network failure returns to idle with the failure (FR-032)', () async {
      repository.resetFailure = AuthFailure.network;
      final controller = PasswordResetController(repository);
      await controller.send(email: 'a@b.co', languageCode: 'en');
      expect(controller.status, PasswordResetStatus.idle);
      expect(controller.failure, AuthFailure.network);
    });

    test('ignores a second send while one is in flight', () async {
      repository.gate = Completer<void>();
      final controller = PasswordResetController(repository);
      final first = controller.send(email: 'a@b.co', languageCode: 'he');
      await controller.send(email: 'a@b.co', languageCode: 'he');
      repository.gate!.complete();
      await first;
      expect(repository.resetCalls, 1);
    });
  });
}
