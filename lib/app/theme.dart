import 'package:flutter/material.dart';

/// Monochrome Material 3 theme following the low-fidelity wireframes (W-01).
///
/// Primary text on the light background and white on the dark primary both
/// exceed the 4.5:1 contrast ratio required by PRD NFR-07.
abstract final class AppTheme {
  static const Color _ink = Color(0xFF1A1A1A);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: _ink,
      dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
    ).copyWith(primary: _ink, onPrimary: Colors.white);

    const radius = BorderRadius.all(Radius.circular(16));

    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF4F4F4),
      // Keeps every interactive element at least 48x48 dp (NFR-07).
      materialTapTargetSize: MaterialTapTargetSize.padded,
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: radius),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
