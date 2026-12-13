import 'package:flutter/material.dart';

import '../../../app/appearance/theme_mode_button.dart';
import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/domain/auth_repository.dart';
import '../../auth/presentation/widgets/account_menu_button.dart';
import '../../../shared/brand/car_care_logo.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/app_card.dart';

/// SCR-02 – Dashboard, empty state only.
///
/// Phase 1 implements exactly what US-01 AC-1 requires after registration:
/// the dashboard in its empty state with "Add vehicle". The button is
/// disabled because vehicle management (FR-006, SCR-04) belongs to
/// Milestone 2 (decision D1); a short note explains this to the user.
/// No other dashboard content is implemented.
class DashboardEmptyScreen extends StatelessWidget {
  const DashboardEmptyScreen({super.key, required this.authRepository});

  /// Used by the account menu to sign out (FR-004).
  final AuthRepository authRepository;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = AppColorTokens.of(context);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.page,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CarSymbol(height: 20, bodyColor: tokens.logoForeground),
            const SizedBox(width: AppSpacing.md),
            Flexible(
              child: Semantics(
                header: true,
                child: Text(
                  l10n.dashboardTitle,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        actions: [
          const ThemeModeButton(),
          AccountMenuButton(repository: authRepository),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.page),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 2 * AppSpacing.page,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.maxContentWidth,
                  ),
                  child: AppCard(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.xxl,
                      AppSpacing.xl,
                      AppSpacing.xl,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ExcludeSemantics(
                          child: Container(
                            width: 112,
                            height: 112,
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: CarSymbol(
                              height: 32,
                              bodyColor: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        Semantics(
                          header: true,
                          child: Text(
                            l10n.dashboardEmptyTitle,
                            style: theme.textTheme.headlineSmall,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          l10n.dashboardEmptyBody,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        AppPrimaryButton(
                          key: const Key('dashboard.addVehicle'),
                          label: l10n.dashboardAddVehicle,
                          icon: Icons.add,
                          // Enabled in Milestone 2 together with SCR-04 (D1).
                          onPressed: null,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ExcludeSemantics(
                              child: Icon(
                                Icons.info_outline,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Flexible(
                              child: Text(
                                l10n.dashboardAddVehicleComingSoon,
                                key: const Key('dashboard.comingSoon'),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
