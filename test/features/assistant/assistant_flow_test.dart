// AI Assistant and History Analysis through the real screens (SCR-02 →
// SCR-10), backed by in-memory repositories and a fake AI service (no
// Firebase, no network, nothing sent to an AI service).
// Traceability: AI-FR-02/03/04/05/06/07/08/10, AI-AC-01 … 08, 11;
// AI-NFR-07/08 (states, HE/EN), NFR-07 (not by colour only), NFR-17.
import 'dart:async';
import 'dart:convert';

import 'package:car_care/features/assistant/data/ai_car_assistant.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/features/maintenance/domain/maintenance_record.dart';
import 'package:car_care/l10n/app_localizations.dart';
import 'package:car_care/shared/ai/ai_service.dart';
import 'package:car_care/shared/presentation/ai_messages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_invoices.dart';
import '../../helpers/fake_record_repositories.dart';
import '../../helpers/fake_vehicle_repository.dart';
import '../../helpers/pump_app.dart';

const _en = Locale('en');
const _he = Locale('he');

String _answer(String text, {bool safety = false}) =>
    jsonEncode({'answer': text, 'safetyConcern': safety});

class _Harness {
  _Harness({bool withVehicle = true, bool withRecords = false}) {
    if (withVehicle) {
      vehicles = FakeVehicleRepository(
        initial: [testVehicle(id: 'v1', createdAt: DateTime(2025))],
      );
    } else {
      vehicles = FakeVehicleRepository();
    }
    if (withRecords) {
      for (var i = 1; i <= 3; i++) {
        maintenance.seed(
          'u1',
          MaintenanceRecord(
            id: 'm$i',
            vehicleId: 'v1',
            details: MaintenanceDetails(
              date: DateTime(2026, i * 3, 1),
              type: MaintenanceEventType.periodicService,
              costAgorot: 45000,
            ),
            createdAt: DateTime(2026),
          ),
        );
      }
    }
  }

  final auth = FakeAuthRepository(initialUser: const AuthUser(uid: 'u1'));
  late final FakeVehicleRepository vehicles;
  final reminders = FakeReminderRepository();
  late final maintenance = FakeMaintenanceRepository(reminders: reminders);
  final ai = FakeAiService(
    response: _answer('Change the oil every 10,000 km.'),
  );
  late AppLocalizations l10n;

  Future<void> start(
    WidgetTester tester, {
    Locale locale = _en,
    bool withAssistant = true,
    Size size = PhoneSizes.large,
    double textScale = 1,
  }) async {
    addTearDown(auth.dispose);
    addTearDown(vehicles.dispose);
    l10n = await l10nFor(locale);
    await pumpCarCareApp(
      tester,
      repository: auth,
      locale: locale,
      size: size,
      textScale: textScale,
      garageServices: fakeGarageServices(
        vehicles: vehicles,
        maintenance: maintenance,
        reminders: reminders,
        assistant: withAssistant ? AiCarAssistant(ai) : null,
      ),
    );
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester) async {
  // The dashboard list is built lazily: scroll until the card exists.
  await tester.scrollUntilVisible(
    find.byKey(const Key('dashboard.assistant')),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await _tap(tester, find.byKey(const Key('dashboard.assistant')));
}

Future<void> _ask(WidgetTester tester, String question) async {
  await tester.enterText(find.byKey(const Key('assistant.question')), question);
  await tester.pump();
  await _tap(tester, find.byKey(const Key('assistant.send')));
}

Future<void> _chooseVehicle(WidgetTester tester) async {
  await _tap(tester, find.byKey(const Key('assistant.vehicle')));
  await tester.tap(find.text('Toyota Corolla (2020)').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('AI-AC-11 / AC-01: from the dashboard without a vehicle, a '
      'general question gets an answer marked as guidance', (tester) async {
    final h = _Harness(withVehicle: false);
    await h.start(tester);
    expect(find.byKey(const Key('dashboard.emptyState')), findsOneWidget);

    await _open(tester);
    expect(find.text(h.l10n.assistantTitle), findsOneWidget);
    expect(find.byKey(const Key('assistant.disclaimer')), findsOneWidget);
    expect(find.text(h.l10n.assistantNoVehicle), findsOneWidget);
    expect(find.byKey(const Key('assistant.empty')), findsOneWidget);
    // Analysis needs a vehicle.
    expect(
      tester
          .widget<OutlinedButton>(
            find.descendant(
              of: find.byKey(const Key('assistant.analyze')),
              matching: find.byType(OutlinedButton),
            ),
          )
          .onPressed,
      isNull,
    );

    await _ask(tester, 'How often should I change the oil?');
    expect(find.text('How often should I change the oil?'), findsOneWidget);
    expect(find.text('Change the oil every 10,000 km.'), findsOneWidget);
    expect(find.text(h.l10n.assistantGuidanceTag), findsOneWidget);
    expect(find.text(h.l10n.assistantBasisGeneral), findsOneWidget);
    expect(find.byKey(const Key('assistant.safety')), findsNothing);
  });

  testWidgets('NFR-02: a loading indicator is shown at once and the field '
      'is cleared', (tester) async {
    final h = _Harness();
    h.ai.gate = Completer<void>();
    await h.start(tester);
    await _open(tester);

    await tester.enterText(find.byKey(const Key('assistant.question')), 'Q');
    await tester.pump();
    await tester.tap(find.byKey(const Key('assistant.send')));
    await tester.pump();
    expect(find.byKey(const Key('assistant.loading')), findsOneWidget);
    expect(find.text(h.l10n.assistantThinking), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('assistant.question')))
          .controller!
          .text,
      isEmpty,
    );

    h.ai.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('assistant.loading')), findsNothing);
    expect(find.byKey(const Key('assistant.answer')), findsOneWidget);
  });

  testWidgets('AI-AC-04: a safety or mechanical question shows that it is '
      'not a diagnosis and the vehicle should be checked', (tester) async {
    final h = _Harness();
    h.ai.response = _answer('Worn pads can cause this.', safety: true);
    await h.start(tester);
    await _open(tester);

    await _ask(tester, 'My brakes squeal');
    expect(find.byKey(const Key('assistant.safety')), findsOneWidget);
    expect(find.text(h.l10n.assistantSafetyNotice), findsOneWidget);
    expect(find.byIcon(Icons.health_and_safety_outlined), findsOneWidget);
  });

  testWidgets('AI-AC-03 / AC-08: a failure is shown with a retry; the app '
      'keeps working', (tester) async {
    final h = _Harness();
    h.ai.failure = AiFailure.timeout;
    await h.start(tester);
    await _open(tester);

    await _ask(tester, 'Why is my car slow?');
    expect(find.byKey(const Key('assistant.error')), findsOneWidget);
    expect(
      find.text(
        h.l10n.assistantFailed(h.l10n.aiFailureMessage(AiFailure.timeout)),
      ),
      findsOneWidget,
    );

    h.ai.failure = null;
    await _tap(tester, find.byKey(const Key('assistant.retry')));
    expect(find.byKey(const Key('assistant.error')), findsNothing);
    expect(find.byKey(const Key('assistant.answer')), findsOneWidget);
    expect(find.text('Why is my car slow?'), findsOneWidget); // asked once

    // The rest of the app still works.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dashboard.selectedVehicle')), findsOneWidget);
  });

  testWidgets('AI-AC-02: a chosen vehicle without maintenance records gets '
      'general answers, and they are marked', (tester) async {
    final h = _Harness();
    await h.start(tester);
    await _open(tester);
    await _chooseVehicle(tester);

    expect(find.byKey(const Key('assistant.noMaintenance')), findsOneWidget);
    await _ask(tester, 'Is a service due?');
    expect(find.byKey(const Key('assistant.generalAnswer')), findsOneWidget);
    expect(find.textContaining('Toyota Corolla 2020'), findsOneWidget);
    final sent =
        (h.ai.requests.single.turns.last.parts.single as AiTextPart).text;
    expect(sent, contains('Vehicle data (JSON)'));
    expect(sent, isNot(contains('12-345-67')));
  });

  testWidgets('AI-AC-06: an analysis without records sends nothing and says '
      'there isn\'t enough data', (tester) async {
    final h = _Harness();
    await h.start(tester);
    await _open(tester);
    await _chooseVehicle(tester);

    await _tap(tester, find.byKey(const Key('assistant.analyze')));
    expect(find.byKey(const Key('assistant.notEnoughData')), findsOneWidget);
    expect(h.ai.requests, isEmpty);
  });

  testWidgets('AI-AC-05 / AC-07: an analysis shows repeats, unusual costs, '
      'observations and suggestions as guidance, with its basis', (
    tester,
  ) async {
    final h = _Harness(withRecords: true);
    h.ai.response = jsonEncode({
      'repeats': ['Periodic service three times this year.'],
      'unusualCosts': ['No unusual costs.'],
      'observations': ['Costs are steady.'],
      'suggestions': ['You may want to compare garage quotes.'],
      'limitations': null,
    });
    await h.start(tester);
    await _open(tester);
    await _chooseVehicle(tester);
    expect(find.byKey(const Key('assistant.noMaintenance')), findsNothing);

    await _tap(tester, find.byKey(const Key('assistant.analyze')));
    expect(find.byKey(const Key('assistant.analysis')), findsOneWidget);
    for (final text in [
      h.l10n.assistantRepeats,
      h.l10n.assistantUnusualCosts,
      h.l10n.assistantObservations,
      h.l10n.assistantSuggestions,
      'Periodic service three times this year.',
      'You may want to compare garage quotes.',
      h.l10n.assistantGuidanceTag,
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.byKey(const Key('assistant.limited')), findsNothing);
    final basis = tester.widget<Text>(find.byKey(const Key('assistant.basis')));
    expect(basis.data, contains('3 maintenance records'));
    expect(h.ai.requests.single.purpose, AiPurpose.historyAnalysis);
  });

  testWidgets('OQ-16: leaving the screen discards the conversation', (
    tester,
  ) async {
    final h = _Harness();
    await h.start(tester);
    await _open(tester);
    await _ask(tester, 'First question');
    expect(find.text('First question'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await _open(tester);
    expect(find.text('First question'), findsNothing);
    expect(find.byKey(const Key('assistant.empty')), findsOneWidget);
  });

  testWidgets('without an AI service the entry point is not shown', (
    tester,
  ) async {
    final h = _Harness();
    await h.start(tester, withAssistant: false);
    expect(find.byKey(const Key('dashboard.assistantCard')), findsNothing);
  });

  testWidgets('NFR-17: Hebrew, RTL, small phone and 2× text, accessibility '
      'guidelines', (tester) async {
    final h = _Harness(withRecords: true);
    h.ai.response = _answer('תשובה לדוגמה.', safety: true);
    final semantics = tester.ensureSemantics();
    await h.start(tester, locale: _he, size: PhoneSizes.small, textScale: 2);
    await _open(tester);

    expect(find.text(h.l10n.assistantTitle), findsWidgets);
    expect(
      Directionality.of(
        tester.element(find.byKey(const Key('assistant.disclaimer'))),
      ),
      TextDirection.rtl,
    );
    await tester.enterText(find.byKey(const Key('assistant.question')), 'שאלה');
    await tester.pump();
    await _tap(tester, find.byKey(const Key('assistant.send')));
    expect(find.text(h.l10n.assistantGuidanceTag), findsOneWidget);
    expect(find.text(h.l10n.assistantSafetyNotice), findsOneWidget);
    expect(h.ai.requests.single.systemInstruction, contains('Hebrew'));
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });
  TextDirection? directionOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).textDirection;

  testWidgets('an English question keeps LTR in the Hebrew UI', (tester) async {
    await _Harness(withVehicle: false).start(tester, locale: _he);
    await _open(tester);
    await _ask(tester, 'Is it safe to keep driving?');
    await _ask(tester, 'מתי הטיפול הבא?');
    await _ask(tester, '2026?');
    expect(
      directionOf(tester, 'Is it safe to keep driving?'),
      TextDirection.ltr,
    );
    expect(directionOf(tester, 'מתי הטיפול הבא?'), TextDirection.rtl);
    // No letters: the direction of the UI.
    expect(directionOf(tester, '2026?'), TextDirection.rtl);
  });

  testWidgets('an answer in another language than the UI keeps its own '
      'direction', (tester) async {
    final h = _Harness(withVehicle: false);
    h.ai.response = _answer('Rotate the tyres every 10,000 km.');
    await h.start(tester, locale: _he);
    await _open(tester);
    await _ask(tester, 'How often should I rotate my tyres?');
    SelectableText answer(String text) => tester.widget<SelectableText>(
      find.widgetWithText(SelectableText, text),
    );
    expect(
      answer('Rotate the tyres every 10,000 km.').textDirection,
      TextDirection.ltr,
    );
    h.ai.response = _answer('כל 10,000 ק"מ.');
    await _ask(tester, 'כל כמה זמן?');
    expect(answer('כל 10,000 ק"מ.').textDirection, TextDirection.rtl);
  });

  testWidgets('a Hebrew question keeps RTL in the English UI', (tester) async {
    await _Harness(withVehicle: false).start(tester);
    await _open(tester);
    await _ask(tester, 'מתי הטיפול הבא?');
    await _ask(tester, 'How much did I spend?');
    await _ask(tester, '2026?');
    expect(directionOf(tester, 'מתי הטיפול הבא?'), TextDirection.rtl);
    expect(directionOf(tester, 'How much did I spend?'), TextDirection.ltr);
    expect(directionOf(tester, '2026?'), TextDirection.ltr);
  });
}
