import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/presentation/record_formats.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../domain/electric_consumption.dart';
import '../domain/fuel_consumption.dart';

/// Trend from two valid results (FUEL-FR-07): average, change from the
/// previous result and a small chart. With fewer results it says so.
///
/// More km/L is better, but fewer kWh/100 km are better, so the wording of
/// the change depends on the kind of consumption.
class TrendCard extends StatelessWidget {
  const TrendCard._({
    super.key,
    required this.values,
    required this.average,
    required this.changePercent,
    required this.lowerIsBetter,
    required this.format,
  });

  factory TrendCard.fuel(ConsumptionTrend? trend, {Key? key}) => TrendCard._(
    key: key,
    values: [for (final r in trend?.results ?? const []) r.kmPerLiter],
    average: trend?.averageKmPerLiter ?? 0,
    changePercent: trend?.changePercent ?? 0,
    lowerIsBetter: false,
    format: (l10n, value) => l10n.formatKmPerLiter(value),
  );

  factory TrendCard.electric(ElectricTrend? trend, {Key? key}) => TrendCard._(
    key: key,
    values: [for (final r in trend?.results ?? const []) r.kwhPer100Km],
    average: trend?.averageKwhPer100Km ?? 0,
    changePercent: trend?.changePercent ?? 0,
    lowerIsBetter: true,
    format: (l10n, value) => l10n.formatKwhPer100Km(value),
  );

  /// Every result, oldest first; empty without a trend.
  final List<double> values;
  final double average;
  final double changePercent;
  final bool lowerIsBetter;
  final String Function(AppLocalizations l10n, double value) format;

  /// Results shown in the chart, the latest ones.
  static const int _maxPoints = 12;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (values.isEmpty) {
      return SectionCard(
        key: const Key('fuel.trend'),
        title: l10n.fuelTrendTitle,
        child: Text(
          l10n.fuelTrendNotEnough,
          key: const Key('fuel.trendNotEnough'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    final direction = changePercent.abs() < 0.05
        ? l10n.fuelTrendSame
        : (changePercent > 0) != lowerIsBetter
        ? l10n.fuelTrendBetter
        : l10n.fuelTrendWorse;
    final shown = values.length > _maxPoints
        ? values.sublist(values.length - _maxPoints)
        : values;
    return SectionCard(
      key: const Key('fuel.trend'),
      title: l10n.fuelTrendTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LabeledValue(
            key: const Key('fuel.trendAverage'),
            label: l10n.fuelTrendAverage,
            value: isolated(format(l10n, average)),
          ),
          LabeledValue(
            key: const Key('fuel.trendChange'),
            label: l10n.fuelTrendChange,
            value: '$direction ${ltr(l10n.formatPercentChange(changePercent))}',
          ),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            label: l10n.fuelTrendChartLabel('${shown.length}'),
            child: ExcludeSemantics(
              child: SizedBox(
                height: 120,
                child: Directionality(
                  // Time runs left to right in the chart in both languages.
                  textDirection: TextDirection.ltr,
                  child: CustomPaint(
                    painter: _TrendPainter(
                      values: shown,
                      line: theme.colorScheme.primary,
                      grid: theme.colorScheme.outlineVariant,
                    ),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({required this.values, required this.line, required this.grid});

  final List<double> values;
  final Color line;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final span = maxV - minV == 0 ? 1.0 : maxV - minV;
    const pad = 8.0;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = pad + (size.height - 2 * pad) * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    Offset point(int i) => Offset(
      pad + (size.width - 2 * pad) * i / (values.length - 1),
      size.height - pad - (size.height - 2 * pad) * (values[i] - minV) / span,
    );
    final path = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(point(i).dx, point(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final dot = Paint()..color = line;
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(point(i), 4, dot);
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.values != values || old.line != line || old.grid != grid;
}
