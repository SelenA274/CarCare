import 'package:flutter/material.dart';

/// An inline message with an icon, so meaning is never conveyed by colour
/// alone (PRD NFR-07). Announced to screen readers as a live region.
class MessageBanner extends StatelessWidget {
  const MessageBanner.error({super.key, required this.message})
    : _isError = true,
      icon = Icons.error_outline;

  const MessageBanner.info({
    super.key,
    required this.message,
    required this.icon,
  }) : _isError = false;

  final String message;
  final IconData icon;
  final bool _isError;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = _isError
        ? scheme.errorContainer
        : scheme.surfaceContainerHighest;
    final foreground = _isError
        ? scheme.onErrorContainer
        : scheme.onSurfaceVariant;

    return Semantics(
      liveRegion: _isError,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: foreground, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message, style: TextStyle(color: foreground)),
            ),
          ],
        ),
      ),
    );
  }
}
