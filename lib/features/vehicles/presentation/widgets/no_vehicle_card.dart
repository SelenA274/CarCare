import 'package:flutter/material.dart';

import '../../../../app/theme_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/brand/car_care_logo.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/app_card.dart';

/// Home and My car without an active vehicle (GAR-AC-01): one clear action,
/// and the way to My Garage when it holds archived vehicles.
class NoVehicleCard extends StatelessWidget {
  const NoVehicleCard({
    super.key,
    required this.hasArchived,
    required this.onAddVehicle,
    required this.onOpenGarage,
  });

  final bool hasArchived;
  final VoidCallback onAddVehicle;
  final VoidCallback onOpenGarage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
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
              hasArchived
                  ? l10n.dashboardNoActiveTitle
                  : l10n.dashboardEmptyTitle,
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
            key: const Key('noVehicle.add'),
            label: l10n.dashboardAddVehicle,
            icon: Icons.add,
            onPressed: onAddVehicle,
          ),
          if (hasArchived) ...[
            const SizedBox(height: AppSpacing.sm),
            AppSecondaryButton(
              key: const Key('noVehicle.garage'),
              label: l10n.dashboardMyVehicles,
              icon: Icons.garage_outlined,
              onPressed: onOpenGarage,
            ),
          ],
        ],
      ),
    );
  }
}
