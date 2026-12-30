import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/station_directory.dart';
import 'station_texts.dart';

/// Sources, licence credit and dates of the data (FSF-FR-02): at the end of
/// the list, and in [showStationSources].
class StationSourcesText extends StatelessWidget {
  const StationSourcesText({super.key, required this.directory, this.style});

  final StationDirectory directory;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      AppLocalizations.of(context).stationSources(directory),
      style:
          style ??
          theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
    );
  }
}

Future<void> showStationSources(
  BuildContext context,
  StationDirectory directory,
) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      key: const Key('station.sourcesSheet'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.xxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              AppLocalizations.of(context).stationSourcesTitle,
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          StationSourcesText(
            directory: directory,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  },
);
