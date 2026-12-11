import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../features/auth/domain/auth_repository.dart';
import '../l10n/app_localizations.dart';
import 'auth_gate.dart';
import 'theme.dart';

/// Root widget: theme, localization and top-level navigation.
class CarCareApp extends StatelessWidget {
  const CarCareApp({
    super.key,
    required this.authRepository,
    this.locale = defaultLocale,
  });

  /// Hebrew is the default interface language (PRD §12, OQ-10).
  ///
  /// There is no language-selection UI in Phase 1 (decision D3); the user
  /// chooses the language in SCR-13 in a later milestone.
  static const Locale defaultLocale = Locale('he');

  final AuthRepository authRepository;

  /// Interface language. Layout direction follows it automatically:
  /// Hebrew -> RTL, English -> LTR (PRD NFR-17).
  final Locale locale;

  /// Returns the supported locale matching [requested]'s language, or
  /// Hebrew when there is none (PRD §12).
  static Locale resolveLocale(Locale? requested, Iterable<Locale> supported) {
    for (final locale in supported) {
      if (locale.languageCode == requested?.languageCode) return locale;
    }
    return defaultLocale;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      // Flutter's default resolution falls back to the first supported
      // locale, which gen-l10n sorts alphabetically ('en'). PRD §12 requires
      // Hebrew as the fallback, so resolve explicitly.
      localeResolutionCallback: resolveLocale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: AuthGate(repository: authRepository),
    );
  }
}
