import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../features/auth/domain/auth_repository.dart';
import '../features/vehicles/application/garage_services.dart';
import '../l10n/app_localizations.dart';
import 'appearance/theme_preference.dart';
import 'auth_gate.dart';
import 'theme.dart';

/// Root widget: theme (Light / Dark / System), localization and top-level
/// navigation.
class CarCareApp extends StatefulWidget {
  const CarCareApp({
    super.key,
    required this.authRepository,
    required this.garageServices,
    this.locale = defaultLocale,
    this.themeController,
  });

  /// Hebrew is the default interface language (PRD §12, OQ-10).
  ///
  /// There is no language-selection UI in Phase 1 (decision D3); the user
  /// chooses the language in SCR-13 in a later milestone.
  static const Locale defaultLocale = Locale('he');

  final AuthRepository authRepository;

  /// Vehicle data, file storage and the image picker (F1 My Garage).
  final GarageServices garageServices;

  /// Interface language. Layout direction follows it automatically:
  /// Hebrew -> RTL, English -> LTR (PRD NFR-17).
  final Locale locale;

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

  @override
  Widget build(BuildContext context) {
    // Fonts follow the resolved interface language (Heebo / Inter).
    final locale = CarCareApp.resolveLocale(
      widget.locale,
      AppLocalizations.supportedLocales,
    );

    return ThemeControllerScope(
      controller: _themeController,
      child: ListenableBuilder(
        listenable: _themeController,
        builder: (context, _) => MaterialApp(
          onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(locale),
          darkTheme: AppTheme.dark(locale),
          themeMode: _themeController.themeMode,
          locale: widget.locale,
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
        ),
      ),
    );
  }
}
