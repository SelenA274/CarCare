import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The user's appearance choice (Design System V1).
enum ThemePreference {
  /// Follows the device setting. Default.
  system,
  light,
  dark;

  ThemeMode get themeMode => switch (this) {
    ThemePreference.system => ThemeMode.system,
    ThemePreference.light => ThemeMode.light,
    ThemePreference.dark => ThemeMode.dark,
  };
}

/// Where the appearance choice is persisted.
///
/// Only this non-sensitive UI preference is stored on the device. No account
/// or business data is cached locally (PRD §12: no offline mode).
abstract interface class ThemePreferenceStore {
  ThemePreference? read();
  Future<void> write(ThemePreference preference);
}

/// [ThemePreferenceStore] backed by `shared_preferences`.
class SharedPreferencesThemePreferenceStore implements ThemePreferenceStore {
  SharedPreferencesThemePreferenceStore(this._prefs);

  static const String storageKey = 'appearance.themePreference';

  final SharedPreferences _prefs;

  @override
  ThemePreference? read() {
    final stored = _prefs.getString(storageKey);
    for (final value in ThemePreference.values) {
      if (value.name == stored) return value;
    }
    // Missing or unknown value -> caller uses the default.
    return null;
  }

  @override
  Future<void> write(ThemePreference preference) =>
      _prefs.setString(storageKey, preference.name);
}

/// Non-persistent store, used by tests and as a safe fallback.
class InMemoryThemePreferenceStore implements ThemePreferenceStore {
  InMemoryThemePreferenceStore([this._value]);

  ThemePreference? _value;

  @override
  ThemePreference? read() => _value;

  @override
  Future<void> write(ThemePreference preference) async => _value = preference;
}

/// Holds the current [ThemePreference] and persists changes.
class ThemeController extends ChangeNotifier {
  ThemeController(this._store)
    : _preference = _store.read() ?? ThemePreference.system;

  final ThemePreferenceStore _store;
  ThemePreference _preference;

  ThemePreference get preference => _preference;
  ThemeMode get themeMode => _preference.themeMode;

  Future<void> setPreference(ThemePreference preference) async {
    if (preference == _preference) return;
    _preference = preference;
    notifyListeners();
    try {
      await _store.write(preference);
    } catch (_) {
      // A failed write only means the choice is not remembered after a
      // restart; the app keeps working with the selected appearance.
    }
  }
}

/// Makes the [ThemeController] available to widgets below the app root.
class ThemeControllerScope extends InheritedNotifier<ThemeController> {
  const ThemeControllerScope({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ThemeControllerScope>()!
      .notifier!;
}
