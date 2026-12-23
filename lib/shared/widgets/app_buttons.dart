import 'package:flutter/material.dart';

import '../../app/motion.dart';

/// [onPressed] with light touch feedback; `null` stays `null` (disabled).
VoidCallback? _withHaptic(VoidCallback? onPressed) => onPressed == null
    ? null
    : () {
        AppHaptics.press();
        onPressed();
      };

/// Full-width primary action (Electric Blue).
///
/// While [isLoading] it shows a progress indicator, is disabled and keeps
/// its size, so a double tap cannot submit twice (PRD NFR-09, NFR-12).
/// Pressed, focused and disabled states come from the app theme.
class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.loadingSemanticsLabel,
  });

  final String label;

  /// `null` disables the button.
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;

  /// Screen-reader text for the progress indicator (PRD NFR-07).
  final String? loadingSemanticsLabel;

  @override
  Widget build(BuildContext context) {
    final Widget child = isLoading
        ? SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Theme.of(context).colorScheme.onSurface,
              semanticsLabel: loadingSemanticsLabel,
            ),
          )
        : Text(label, textAlign: TextAlign.center);

    final onTap = isLoading ? null : _withHaptic(onPressed);
    return SizedBox(
      width: double.infinity,
      child: PressScale(
        builder: (context, states) => icon == null || isLoading
            ? FilledButton(
                statesController: states,
                onPressed: onTap,
                child: child,
              )
            : FilledButton.icon(
                statesController: states,
                onPressed: onTap,
                icon: Icon(icon),
                label: child,
              ),
      ),
    );
  }
}

/// Full-width secondary action (outlined).
class AppSecondaryButton extends StatelessWidget {
  const AppSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final text = Text(label, textAlign: TextAlign.center);
    return SizedBox(
      width: double.infinity,
      child: PressScale(
        builder: (context, states) => icon == null
            ? OutlinedButton(
                statesController: states,
                onPressed: _withHaptic(onPressed),
                child: text,
              )
            : OutlinedButton.icon(
                statesController: states,
                onPressed: _withHaptic(onPressed),
                icon: Icon(icon),
                label: text,
              ),
      ),
    );
  }
}
