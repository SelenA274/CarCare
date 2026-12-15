import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/appearance/language_button.dart';
import '../../../../app/appearance/theme_mode_button.dart';
import '../../../../app/theme_tokens.dart';
import '../../../../shared/brand/car_care_logo.dart';

/// Split design shared by the authentication screens (Design System V1):
///
/// * Upper section: dark navy hero with logo, a subtle car silhouette, a
///   restrained Electric Blue glow, and a short welcome title/subtitle.
/// * Lower section: rounded sheet holding the form.
///
/// The whole page scrolls as one unit, so it works with the keyboard open,
/// on small phones and with large system text (PRD NFR-07).
class AuthSplitLayout extends StatelessWidget {
  const AuthSplitLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.leading,
  });

  final String title;
  final String subtitle;

  /// Optional control at the start of the header (e.g. a back button).
  final Widget? leading;

  /// Form content of the lower section.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = AppColorTokens.of(context);
    final scaffold = Theme.of(context).scaffoldBackgroundColor;
    // Read here, above the Scaffold: the Scaffold removes the keyboard
    // inset from the MediaQuery it gives its body.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The hero is always navy, so status-bar icons are always light.
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _Hero(
                title: title,
                subtitle: subtitle,
                leading: leading,
                keyboardOpen: keyboardOpen,
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: ColoredBox(
                // Fills the rounded corners with the hero's bottom colour.
                color: tokens.heroEnd,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scaffold,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(AppRadii.sheet),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.page,
                        AppSpacing.xxl,
                        AppSpacing.page,
                        AppSpacing.xl,
                      ),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: AppSpacing.maxContentWidth,
                          ),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.title,
    required this.subtitle,
    required this.keyboardOpen,
    this.leading,
  });

  final String title;
  final String subtitle;
  final Widget? leading;
  final bool keyboardOpen;

  /// Below this screen height the hero uses its compact form.
  static const double compactHeightBreakpoint = 700;

  @override
  Widget build(BuildContext context) {
    final tokens = AppColorTokens.of(context);
    final text = Theme.of(context).textTheme;
    final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
    // On short screens, with large system text or while typing, the hero
    // shrinks its spacing and decoration (never the text size) so the form
    // stays on screen (Design System V1 §8, NFR-07).
    final compact =
        keyboardOpen ||
        textScale > 1.3 ||
        MediaQuery.sizeOf(context).height < compactHeightBreakpoint;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tokens.heroStart, tokens.heroStart, tokens.heroEnd],
          stops: const [0, 0.35, 1],
        ),
      ),
      child: Stack(
        children: [
          // Restrained Electric Blue light, top end corner.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const AlignmentDirectional(0.9, -0.9),
                    radius: 0.9,
                    colors: [
                      tokens.heroGlow.withValues(alpha: 0.32),
                      tokens.heroGlow.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Subtle automotive silhouette, purely decorative.
          //
          // Drawn without speed lines: the symbol is never mirrored, so in
          // the LTR (English) layout its trailing speed lines fell inside the
          // title/subtitle block and visibly crossed the text. The faint body
          // alone stays behind the text without hurting legibility; the
          // Electric Blue speed lines remain in the logo above.
          if (!compact)
            PositionedDirectional(
              end: -36,
              bottom: 8,
              child: CarSymbol(
                key: const Key('auth.heroCar'),
                height: 96,
                bodyColor: tokens.heroForeground.withValues(alpha: 0.07),
                showSpeedLines: false,
              ),
            ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                compact ? 0 : AppSpacing.sm,
                AppSpacing.lg,
                compact ? AppSpacing.xl : AppSpacing.xxl + AppSpacing.sm,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.maxContentWidth + 2 * AppSpacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ?leading,
                          const Spacer(),
                          LanguageButton(color: tokens.heroForeground),
                          ThemeModeButton(color: tokens.heroForeground),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!compact) const SizedBox(height: AppSpacing.sm),
                            CarCareLogo(
                              variant: LogoVariant.onDark,
                              height: compact ? 22 : 30,
                            ),
                            SizedBox(
                              height: compact ? AppSpacing.lg : AppSpacing.xxl,
                            ),
                            Semantics(
                              header: true,
                              child: Text(
                                title,
                                key: const Key('auth.title'),
                                style:
                                    (compact
                                            ? text.headlineSmall
                                            : text.headlineMedium)
                                        ?.copyWith(
                                          color: tokens.heroForeground,
                                        ),
                              ),
                            ),
                            // Supplementary; hidden only while typing.
                            if (!keyboardOpen) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                subtitle,
                                style: text.bodyLarge?.copyWith(
                                  color: tokens.heroMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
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
