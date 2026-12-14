import 'package:flutter/material.dart';

import '../../../../app/theme_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/data/data_failure.dart';
import '../../../../shared/presentation/data_messages.dart';
import '../../../../shared/widgets/app_buttons.dart';
import '../../../../shared/widgets/message_banner.dart';

/// Shown while the vehicles load for the first time.
class GarageLoadingView extends StatelessWidget {
  const GarageLoadingView({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: CircularProgressIndicator(
        key: const Key('garage.loading'),
        semanticsLabel: AppLocalizations.of(context).garageLoading,
      ),
    ),
  );
}

/// Shown when the vehicles could not be loaded, with retry.
class GarageErrorView extends StatelessWidget {
  const GarageErrorView({
    super.key,
    required this.failure,
    required this.onRetry,
  });

  final DataFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MessageBanner.error(
          key: const Key('garage.loadError'),
          message: l10n.garageLoadFailed(l10n.dataFailureMessage(failure)),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppSecondaryButton(
          key: const Key('garage.retry'),
          label: l10n.commonRetry,
          icon: Icons.refresh,
          onPressed: onRetry,
        ),
      ],
    );
  }
}
