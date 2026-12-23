import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../features/auth/domain/auth_repository.dart';
import '../features/vehicles/application/garage_services.dart';
import '../l10n/app_localizations.dart';
import 'appearance/language_preference.dart';
import 'appearance/theme_preference.dart';
import 'auth_gate.dart';
import 'theme.dart';
import 'motion.dart';

/// Root widget: theme (Light / Dark / System), localization and top-level
/// navigation.
class CarCareApp extends StatefulWidget {
  const CarCareApp({
    super.key,
    required this.authRepository,
    required this.garageServices,
    this.locale = defaultLocale,
    this.themeController,
    this.languageController,
  });

  /// Hebrew is the default interface language (PRD §12, OQ-10). The user
  /// changes it with the language button (LanguageButton).
  static const Locale defaultLocale = Locale('he');

  final AuthRepository authRepository;

  /// Vehicle data, file storage and the image picker (F1 My Garage).
  final GarageServices garageServices;

  /// Initial interface language when [languageController] is omitted.
  /// Layout direction follows the language automatically: Hebrew -> RTL,
  /// English -> LTR (PRD NFR-17).
  final Locale locale;

  /// Interface-language preference (persisted by main.dart). When omitted,
  /// a non-persistent controller starting with [locale] is used.
  final LanguageController? languageController;

  /// Appearance preference. When omitted, a non-persistent controller that
  /// follows the system setting is used.
  final ThemeController? themeController;

  /// Returns the supported locale matching [requested]'s language, or
  /// Hebrew when there is none (PRD §12).
  static Locale resolveLocale(Locale? requested, Iterable<Locale> supported) {
    for (final locale in supported) {
      if (locale.languageCode == requested?.languageCode) return locale;
    }
    return defaultLocale;
  }

  @override
  State<CarCareApp> createState() => _CarCareAppState();
}

class _CarCareAppState extends State<CarCareApp> {
  late final ThemeController _themeController =
      widget.themeController ?? ThemeController(InMemoryThemePreferenceStore());
  late final LanguageController _languageController =
      widget.languageController ??
      LanguageController(
        InMemoryLanguagePreferenceStore(),
        initial: CarCareApp.resolveLocale(
          widget.locale,
          AppLocalizations.supportedLocales,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return LanguageControllerScope(
      controller: _languageController,
      child: ThemeControllerScope(
        controller: _themeController,
        child: ListenableBuilder(
          // A language change rebuilds the app at once: every screen,
          // the direction (RTL / LTR) and the fonts (Heebo / Inter).
          listenable: Listenable.merge([_themeController, _languageController]),
          builder: (context, _) => _app(_languageController.locale),
        ),
      ),
    );
  }

  Widget _app(Locale locale) => MaterialApp(
    onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(locale),
    darkTheme: AppTheme.dark(locale),
    themeMode: _themeController.themeMode,
    themeAnimationDuration: AppMotion.of(context, AppMotion.theme),
    themeAnimationCurve: Curves.easeInOut,
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    // Flutter's default resolution falls back to the first supported
    // locale, which gen-l10n sorts alphabetically ('en'). PRD §12
    // requires Hebrew as the fallback, so resolve explicitly.
    localeResolutionCallback: CarCareApp.resolveLocale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: AuthGate(
      repository: widget.authRepository,
      garageServices: widget.garageServices,
    ),
  );
}
