import 'package:flutter/material.dart';

import '../../../../app/theme_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/presentation/record_formats.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../domain/reminder.dart';
import '../reminder_messages.dart';

/// The state of a reminder as a tag with an icon and text: "Overdue" is
/// never shown by colour alone (NFR-07, REM-FR-07).
class ReminderStateTag extends StatelessWidget {
  const ReminderStateTag({super.key, required this.state});

  final ReminderState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = switch (state) {
      ReminderState.overdue => (scheme.errorContainer, scheme.onErrorContainer),
      ReminderState.upcoming => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      _ => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(reminderStateIcon(state), size: 14, color: foreground),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              l10n.reminderStateLabel(state),
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

/// One reminder in a list (SCR-09, dashboard): type, due date, how far
/// away (or how late) and its state. Read as one item by screen readers.
class ReminderTile extends StatelessWidget {
  const ReminderTile({
    super.key,
    required this.reminder,
    required this.today,
    required this.onTap,
  });

  final Reminder reminder;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = reminder.stateOn(today);
    final timing = l10n.reminderTiming(reminder, today);
    final due = l10n.reminderDueOn(l10n.formatDate(reminder.dueDate));
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: MergeSemantics(
          child: ListTile(
            key: Key('reminder.${reminder.id}'),
            minVerticalPadding: AppSpacing.md,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
            ),
            leading: ExcludeSemantics(
              child: Icon(
                reminderTypeIcon(reminder.type),
                color: state == ReminderState.overdue
                    ? theme.colorScheme.error
                    : theme.colorScheme.primary,
              ),
            ),
            title: Text(l10n.reminderTypeLabel(reminder.type)),
            subtitle: Text(timing == null ? due : '$due · $timing'),
            trailing: ReminderStateTag(state: state),
            onTap: onTap,
          ),
        ),
      ),
    );
  }
}
