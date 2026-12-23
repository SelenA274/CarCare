import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Explains that a service is not part of this build. Its entry stays
/// visible, so the navigation is the same in every build.
Future<void> showUnavailableDialog(
  BuildContext context, {
  required String title,
}) => showDialog<void>(
  context: context,
  builder: (context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: const Key('service.unavailable'),
      icon: const Icon(Icons.cloud_off_outlined),
      title: Text(title),
      content: Text(l10n.serviceUnavailable),
      actions: [
        TextButton(
          key: const Key('service.unavailableClose'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonClose),
        ),
      ],
    );
  },
);
