import 'package:flutter/material.dart';

import '../../app/theme_tokens.dart';

/// Which background the logo sits on.
enum LogoVariant {
  /// Light car body and wordmark, for the navy hero header.
  onDark,

  /// Navy car body and wordmark, for light backgrounds.
  onLight,

  /// Picks [onDark] or [onLight] from the current theme.
  adaptive,
}

/// CarCare brand symbol: a minimal, aerodynamic coupe in side profile with
/// speed lines. Drawn in code (no image assets), so it stays sharp at every
/// size. The same geometry is exported as SVG in docs/brand/.
///
/// Logos are never mirrored, including in the RTL (Hebrew) interface.
class CarSymbol extends StatelessWidget {
  const CarSymbol({
    super.key,
    required this.height,
    required this.bodyColor,
    this.accentColor = BrandColors.electricBlue,
    this.showSpeedLines = true,
  });

  final double height;
  final Color bodyColor;
  final Color accentColor;
  final bool showSpeedLines;

  /// Width / height of the symbol's design grid (72 x 32).
  static const double aspectRatio = 72 / 32;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: height * aspectRatio,
        height: height,
        child: CustomPaint(
          painter: _CarSymbolPainter(
            bodyColor: bodyColor,
            accentColor: accentColor,
            showSpeedLines: showSpeedLines,
          ),
        ),
      ),
    );
  }
}

class _CarSymbolPainter extends CustomPainter {
  _CarSymbolPainter({
    required this.bodyColor,
    required this.accentColor,
    required this.showSpeedLines,
  });

  final Color bodyColor;
  final Color accentColor;
  final bool showSpeedLines;

  static Path _body() => Path()
    ..moveTo(11, 23)
    ..cubicTo(11, 19.5, 12.5, 17.5, 16, 16.8)
    ..lineTo(25, 15.2)
    ..cubicTo(29.5, 10.5, 35, 7.5, 43, 7.5)
    ..cubicTo(50, 7.5, 55.5, 10, 60, 14.3)
    ..lineTo(67, 16.2)
    ..cubicTo(69.5, 16.9, 70.5, 18.6, 70.5, 21)
    ..lineTo(70.5, 23)
    ..cubicTo(70.5, 24.1, 69.6, 25, 68.5, 25)
    ..lineTo(13, 25)
    ..cubicTo(11.9, 25, 11, 24.1, 11, 23)
    ..close();

  static Path _window() => Path()
    ..moveTo(29.5, 15)
    ..cubicTo(33, 11.3, 37, 9.6, 42.5, 9.6)
    ..cubicTo(48, 9.6, 52.5, 11.4, 56, 14.6)
    ..lineTo(55.6, 15.2)
    ..lineTo(29.5, 15.6)
    ..close();

  static Path _circle(double x, double y, double r) =>
      Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 72, size.height / 32);

    var body = Path.combine(PathOperation.difference, _body(), _window());
    for (final x in const [24.0, 58.0]) {
      body = Path.combine(PathOperation.difference, body, _circle(x, 25, 6.6));
    }
    final fill = Paint()
      ..color = bodyColor
      ..isAntiAlias = true;
    canvas.drawPath(body, fill);

    for (final x in const [24.0, 58.0]) {
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          _circle(x, 25, 5),
          _circle(x, 25, 1.8),
        ),
        fill,
      );
    }

    if (showSpeedLines) {
      final line = Paint()
        ..color = accentColor
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas
        ..drawLine(const Offset(3, 12.5), const Offset(18, 12.5), line)
        ..drawLine(const Offset(1.5, 18.5), const Offset(8, 18.5), line)
        ..drawLine(const Offset(4.5, 22.5), const Offset(8, 22.5), line);
    }
  }

  @override
  bool shouldRepaint(_CarSymbolPainter old) =>
      old.bodyColor != bodyColor ||
      old.accentColor != accentColor ||
      old.showSpeedLines != showSpeedLines;
}

/// Symbol plus "CarCare" wordmark. Announced to screen readers as "CarCare".
class CarCareLogo extends StatelessWidget {
  const CarCareLogo({
    super.key,
    this.variant = LogoVariant.adaptive,
    this.height = 32,
  });

  final LogoVariant variant;

  /// Height of the symbol; the wordmark scales with it.
  final double height;

  static const String wordmark = 'CarCare';

  @override
  Widget build(BuildContext context) {
    final onDark = switch (variant) {
      LogoVariant.onDark => true,
      LogoVariant.onLight => false,
      LogoVariant.adaptive => Theme.of(context).brightness == Brightness.dark,
    };
    final body = onDark ? BrandColors.white : BrandColors.midnightNavy;

    // "Care" in Electric Blue. On navy it is used only at large logo size,
    // where it meets the 3:1 large-text contrast (3.37:1).
    final style = TextStyle(
      fontFamily: 'Inter',
      fontFamilyFallback: const ['Heebo'],
      fontWeight: FontWeight.w800,
      fontSize: height * 0.82,
      height: 1,
      letterSpacing: -0.5,
      color: body,
    );

    return Semantics(
      label: wordmark,
      image: true,
      child: ExcludeSemantics(
        // The brand lock-up keeps its LTR order in the Hebrew interface.
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CarSymbol(height: height, bodyColor: body),
              SizedBox(width: height * 0.3),
              Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Car'),
                    const TextSpan(
                      text: 'Care',
                      style: TextStyle(color: BrandColors.electricBlue),
                    ),
                  ],
                ),
                style: style,
                // The wordmark is part of the logo: it does not grow with the
                // system font size, so the lock-up never wraps.
                textScaler: TextScaler.noScaling,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
