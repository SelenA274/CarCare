import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/presentation/record_formats.dart';

/// Source, licence credit and date of the data (GRF-FR-02).
class GarageDataSource extends StatelessWidget {
  const GarageDataSource({super.key, required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Text(
      l10n.finderSource(l10n.formatDate(date)),
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
