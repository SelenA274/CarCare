import 'package:flutter/material.dart';

import '../../app/theme_tokens.dart';
import '../../app/motion.dart';
import 'animated_amount.dart';

enum _BannerKind { error, success, info }

/// Inline feedback message with an icon, so meaning is never conveyed by
/// colour alone (PRD NFR-07). Error and success messages are live regions,
/// so screen readers announce them when they appear.
class MessageBanner extends StatelessWidget {
  const MessageBanner.error({super.key, required this.message})
    : _kind = _BannerKind.error,
      icon = Icons.error_outline;

  const MessageBanner.success({
    super.key,
    required this.message,
    this.icon = Icons.check_circle_outline,
  }) : _kind = _BannerKind.success;

  const MessageBanner.info({
    super.key,
    required this.message,
    required this.icon,
  }) : _kind = _BannerKind.info;

  final String message;
  final IconData icon;
  final _BannerKind _kind;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = AppColorTokens.of(context);
    final (background, foreground) = switch (_kind) {
      _BannerKind.error => (scheme.errorContainer, scheme.onErrorContainer),
      _BannerKind.success => (
        tokens.successContainer,
        tokens.onSuccessContainer,
      ),
      _BannerKind.info => (tokens.infoContainer, tokens.onInfoContainer),
    };

    final banner = Semantics(
      liveRegion: _kind != _BannerKind.info,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md + 2),
        decoration: BoxDecoration(
          color: background,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.card)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: _kind == _BannerKind.success
                  ? AnimatedValue(
                      value: 1,
                      curve: AppMotion.pop,
                      builder: (context, value) => Transform.scale(
                        scale: 0.6 + 0.4 * value,
                        child: Icon(icon, color: foreground, size: 22),
                      ),
                    )
                  : Icon(icon, color: foreground, size: 22),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
    // Results appear on an open screen; notes are part of the page.
    return _kind == _BannerKind.info
        ? banner
        : ContentFade(phase: message, fadeOnFirstBuild: true, child: banner);
  }
}
