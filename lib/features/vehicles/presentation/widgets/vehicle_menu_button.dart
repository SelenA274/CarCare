import 'package:flutter/material.dart';

import '../../../../app/theme_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/vehicle.dart';

enum _MenuAction { edit, archive, delete }

/// Per-vehicle menu (GAR-FR-03, GAR-FR-05): edit, archive and delete for an
/// active vehicle; only delete for an archived one (read-only, no restore
/// in this release).
class VehicleMenuButton extends StatelessWidget {
  const VehicleMenuButton({
    super.key,
    required this.vehicle,
    required this.onEdit,
    required this.onArchive,
    required this.onDelete,
    this.enabled = true,
  });

  final Vehicle vehicle;
  final VoidCallback onEdit;
  final VoidCallback onArchive;
  final VoidCallback onDelete;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = Theme.of(context).colorScheme.error;

    PopupMenuItem<_MenuAction> item(
      _MenuAction action,
      IconData icon,
      String label, {
      Color? color,
    }) => PopupMenuItem<_MenuAction>(
      key: Key('vehicleMenu.${action.name}'),
      value: action,
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(label, style: TextStyle(color: color)),
          ),
        ],
      ),
    );

    return PopupMenuButton<_MenuAction>(
      tooltip: l10n.vehicleMenuTooltip(vehicle.displayName),
      icon: const Icon(Icons.more_vert),
      enabled: enabled,
      onSelected: (action) => switch (action) {
        _MenuAction.edit => onEdit(),
        _MenuAction.archive => onArchive(),
        _MenuAction.delete => onDelete(),
      },
      itemBuilder: (context) => [
        if (vehicle.isActive) ...[
          item(_MenuAction.edit, Icons.edit_outlined, l10n.vehicleActionEdit),
          item(
            _MenuAction.archive,
            Icons.inventory_2_outlined,
            l10n.vehicleActionArchive,
          ),
        ],
        item(
          _MenuAction.delete,
          Icons.delete_forever_outlined,
          l10n.vehicleActionDelete,
          color: error,
        ),
      ],
    );
  }
}
