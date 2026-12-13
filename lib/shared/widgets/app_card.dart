import 'package:flutter/material.dart';

import '../../app/theme_tokens.dart';

/// Content card with the design-system radius (16 dp) and padding.
/// Colours and border come from the app theme's `cardTheme`.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}
