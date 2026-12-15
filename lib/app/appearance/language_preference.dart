import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';

/// Where the interface-language choice is persisted.
///
/// Like the appearance choice, only this non-sensitive UI preference is
/// stored on the device (PRD §12: no offline mode).
abstract interface class LanguagePreferenceStore {
  /// The stored language code ('he', 'en'), or `null` when none is stored.
  String? read();
  Future<void> write(String languageCode);
}

/// [LanguagePreferenceStore] backed by `shared_preferences`.
class SharedPreferencesLanguagePreferenceStore
    implements LanguagePreferenceStore {
  SharedPreferencesLanguagePreferenceStore(this._prefs);

  static const String storageKey = 'appearance.language';

  final SharedPreferences _prefs;

  @override
  String? read() => _prefs.getString(storageKey);

  @override
  Future<void> write(String languageCode) =>
      _prefs.setString(storageKey, languageCode);
}

/// Non-persistent store, used by tests and as a safe fallback.
class InMemoryLanguagePreferenceStore implements LanguagePreferenceStore {
  InMemoryLanguagePreferenceStore([this._value]);

  String? _value;

  @override
  String? read() => _value;

  @override
  Future<void> write(String languageCode) async => _value = languageCode;
}

/// Holds the interface language (Hebrew or English) and persists changes.
/// The layout direction follows it: Hebrew RTL, English LTR (PRD NFR-17).
class LanguageController extends ChangeNotifier {
  /// Starts with the stored language, or [initial] when none (or an
  /// unsupported one) is stored.
  LanguageController(this._store, {required Locale initial})
    : _locale =
          _supported(_store.read()) ??
          _supported(initial.languageCode) ??
          const Locale('he');

  final LanguagePreferenceStore _store;
  Locale _locale;

  Locale get locale => _locale;

  static Locale? _supported(String? languageCode) {
    for (final locale in AppLocalizations.supportedLocales) {
      if (locale.languageCode == languageCode) return locale;
    }
    return null;
  }

  Future<void> setLanguage(String languageCode) async {
    final locale = _supported(languageCode);
    if (locale == null || locale == _locale) return;
    _locale = locale;
    notifyListeners();
    try {
      await _store.write(locale.languageCode);
    } catch (_) {
      // A failed write only means the choice is not remembered after a
      // restart; the app keeps working in the selected language.
    }
  }
}

/// Makes the [LanguageController] available to widgets below the app root.
class LanguageControllerScope extends InheritedNotifier<LanguageController> {
  const LanguageControllerScope({
    super.key,
    required LanguageController controller,
    required super.child,
  }) : super(notifier: controller);

  static LanguageController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<LanguageControllerScope>()
      ?.notifier;
}
