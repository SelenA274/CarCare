import 'package:flutter/material.dart';

import '../../app/motion.dart';

/// Rebuilds [builder] while the number moves from 0, or from the previous
/// value, to [value]. With reduced motion it shows [value] at once.
class AnimatedValue extends StatelessWidget {
  const AnimatedValue({
    super.key,
    required this.value,
    required this.builder,
    this.curve = AppMotion.enter,
  });

  final double value;
  final Widget Function(BuildContext context, double value) builder;
  final Curve curve;

  @override
  Widget build(BuildContext context) => AppMotion.isReduced(context)
      ? builder(context, value)
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value),
          duration: AppMotion.value,
          curve: curve,
          builder: (context, value, _) => builder(context, value),
        );
}

/// An amount that counts up to [value] once. Screen readers always get the
/// final amount, never a number on the way to it.
class AnimatedAmount extends StatelessWidget {
  const AnimatedAmount({
    super.key,
    required this.value,
    required this.format,
    this.textKey,
    this.style,
  });

  final double value;
  final String Function(double value) format;
  final Key? textKey;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => AnimatedValue(
    value: value,
    builder: (context, shown) => Text(
      format(shown),
      key: textKey,
      semanticsLabel: format(value),
      style: style,
    ),
  );
}
