import 'package:car_care/app/motion.dart';
import 'package:car_care/app/theme.dart';
import 'package:car_care/features/auth/domain/auth_repository.dart';
import 'package:car_care/shared/widgets/animated_amount.dart';
import 'package:car_care/shared/widgets/app_buttons.dart';
import 'package:car_care/shared/widgets/message_banner.dart';
import 'package:car_care/shared/widgets/result_snack_bar.dart';
import 'package:car_care/shared/widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/pump_app.dart';

const _he = Locale('he');

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light(_he),
    home: Scaffold(body: Center(child: child)),
  ),
);

void _removeAnimations(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// Records every vibration the app asks for.
List<Object?> _haptics(WidgetTester tester) {
  final calls = <Object?>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return calls;
}

double _opacityOf(WidgetTester tester, Finder child) => tester
    .widget<FadeTransition>(
      find.ancestor(of: child, matching: find.byType(FadeTransition)).first,
    )
    .opacity
    .value;

double _scaleOf(WidgetTester tester) => tester
    .widget<ScaleTransition>(
      find.descendant(
        of: find.byType(PressScale),
        matching: find.byType(ScaleTransition),
      ),
    )
    .scale
    .value;

void main() {
  Widget amount(double value) => AnimatedAmount(
    value: value,
    format: (v) => '${v.round()}',
    textKey: const Key('amount'),
  );
  String shown(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('amount'))).data!;

  group('amounts', () {
    testWidgets('count up to the exact value; screen readers only get the '
        'final one', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, amount(345050));
      await tester.pump(const Duration(milliseconds: 100));
      expect(int.parse(shown(tester)), inExclusiveRange(0, 345050));
      expect(find.bySemanticsLabel('345050'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(shown(tester), '345050');
      semantics.dispose();
    });

    testWidgets('continue from the old value when it changes', (tester) async {
      await _pump(tester, amount(1000));
      await tester.pumpAndSettle();
      await _pump(tester, amount(2000));
      await tester.pump(const Duration(milliseconds: 50));
      expect(int.parse(shown(tester)), inInclusiveRange(1000, 2000));
      await tester.pumpAndSettle();
      expect(shown(tester), '2000');
    });

    testWidgets('are final at once with reduced motion', (tester) async {
      _removeAnimations(tester);
      await _pump(tester, amount(1000));
      expect(shown(tester), '1000');
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('content', () {
    Widget page(ContentPhase phase, {VoidCallback? onTap}) => ContentFade(
      phase: phase,
      child: phase == ContentPhase.loading
          ? const SkeletonCards(semanticsLabel: 'loading')
          : TextButton(onPressed: onTap, child: const Text('done')),
    );

    testWidgets('replaces the placeholder at once and is usable while it '
        'fades in', (tester) async {
      var taps = 0;
      await _pump(tester, page(ContentPhase.loading));
      await _pump(tester, page(ContentPhase.content, onTap: () => taps++));
      expect(find.byType(SkeletonCards), findsNothing);
      expect(_opacityOf(tester, find.text('done')), lessThan(1));
      await tester.tap(find.text('done'));
      expect(taps, 1);
      await tester.pumpAndSettle();
      expect(_opacityOf(tester, find.text('done')), 1);
    });

    testWidgets('does not move with reduced motion', (tester) async {
      _removeAnimations(tester);
      await _pump(tester, page(ContentPhase.loading));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.hasRunningAnimations, isFalse);
      await _pump(tester, page(ContentPhase.content));
      expect(_opacityOf(tester, find.text('done')), 1);
    });

    testWidgets('the placeholder is one labelled item for screen readers', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, page(ContentPhase.loading));
      expect(find.bySemanticsLabel('loading'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a message is announced from the first frame', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, const MessageBanner.error(message: 'failed'));
      expect(find.bySemanticsLabel('failed'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(_opacityOf(tester, find.text('failed')), 1);
      semantics.dispose();
    });
  });

  group('buttons', () {
    testWidgets('shrink while pressed, act once and return', (tester) async {
      final haptics = _haptics(tester);
      var taps = 0;
      await _pump(
        tester,
        AppPrimaryButton(label: 'save', onPressed: () => taps++),
      );
      final press = await tester.startGesture(
        tester.getCenter(find.text('save')),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 150));
      expect(_scaleOf(tester), PressScale.pressedScale);
      await press.up();
      await tester.pumpAndSettle();
      expect(_scaleOf(tester), 1);
      expect(taps, 1);
      expect(haptics, ['HapticFeedbackType.lightImpact']);
    });

    testWidgets('keep their size with reduced motion', (tester) async {
      _removeAnimations(tester);
      await _pump(tester, AppSecondaryButton(label: 'x', onPressed: () {}));
      final press = await tester.startGesture(tester.getCenter(find.text('x')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(_scaleOf(tester), 1);
      await press.up();
      await tester.pumpAndSettle();
    });

    testWidgets('do nothing while disabled', (tester) async {
      final haptics = _haptics(tester);
      await _pump(tester, const AppPrimaryButton(label: 'x', onPressed: null));
      await tester.tap(find.text('x'));
      await tester.pumpAndSettle();
      expect(haptics, isEmpty);
    });
  });

  testWidgets('only a confirmed result vibrates', (tester) async {
    final haptics = _haptics(tester);
    await _pump(tester, const SizedBox());
    final messenger = tester.state<ScaffoldMessengerState>(
      find.byType(ScaffoldMessenger),
    );
    showResultSnackBar(
      messenger,
      key: const Key('failed'),
      message: 'failed',
      success: false,
    );
    expect(haptics, isEmpty);
    showResultSnackBar(messenger, key: const Key('ok'), message: 'ok');
    expect(haptics, ['HapticFeedbackType.mediumImpact']);
    await tester.pumpAndSettle();
  });

  group('bottom bar', () {
    Rect pill(WidgetTester tester) => tester.getRect(
      find.descendant(
        of: find.byKey(const Key('nav.indicator')),
        matching: find.byType(DecoratedBox),
      ),
    );

    for (final locale in const [Locale('he'), Locale('en')]) {
      testWidgets('the highlight sits exactly behind the selected icon '
          '(${locale.languageCode})', (tester) async {
        await pumpCarCareApp(
          tester,
          repository: FakeAuthRepository(
            initialUser: const AuthUser(uid: 'u1'),
          ),
          locale: locale,
        );
        for (final tab in ['home', 'myCar', 'services', 'account']) {
          final button = find.byKey(Key('nav.$tab'));
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(
            (pill(tester).center - tester.getCenter(button)).distance,
            lessThan(0.5),
            reason: tab,
          );
          expect(pill(tester).size, const Size(56, 48));
        }
      });
    }

    testWidgets('jumps instead of sliding with reduced motion', (tester) async {
      _removeAnimations(tester);
      await pumpCarCareApp(
        tester,
        repository: FakeAuthRepository(initialUser: const AuthUser(uid: 'u1')),
      );
      final button = find.byKey(const Key('nav.account'));
      await tester.tap(button);
      await tester.pump();
      await tester.pump();
      expect(
        (pill(tester).center - tester.getCenter(button)).distance,
        lessThan(0.5),
      );
    });
  });
}
