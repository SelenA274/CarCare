import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

/// SCR-02 – Dashboard, empty state only.
///
/// Phase 1 implements exactly what US-01 AC-1 requires after registration:
/// the dashboard in its empty state with "Add vehicle". The button is
/// disabled because vehicle management (FR-006, SCR-04) belongs to
/// Milestone 2 (decision D1). No other dashboard content is implemented.
class DashboardEmptyScreen extends StatelessWidget {
  const DashboardEmptyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.dashboardTitle)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.directions_car_outlined,
                    size: 72,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.dashboardEmptyTitle,
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.dashboardEmptyBody,
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  key: const Key('dashboard.addVehicle'),
                  // Enabled in Milestone 2 together with SCR-04 (D1).
                  onPressed: null,
                  icon: const Icon(Icons.add),
                  label: Text(l10n.dashboardAddVehicle),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
