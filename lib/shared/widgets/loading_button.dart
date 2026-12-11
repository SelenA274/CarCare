import 'package:flutter/material.dart';

/// Full-width primary button that shows a progress indicator and is
/// disabled while [isLoading] is true (PRD NFR-09, NFR-12).
class LoadingButton extends StatelessWidget {
  const LoadingButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.isLoading,
    required this.loadingSemanticsLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  /// Screen-reader text for the progress indicator (PRD NFR-07).
  final String loadingSemanticsLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        child: isLoading
            ? SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  semanticsLabel: loadingSemanticsLabel,
                ),
              )
            : Text(label),
      ),
    );
  }
}
