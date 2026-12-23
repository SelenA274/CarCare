import 'package:flutter/material.dart';

import '../../app/theme_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../data/data_failure.dart';
import '../formatting/text_limit.dart';
import '../presentation/data_messages.dart';
import '../presentation/record_formats.dart';
import 'app_buttons.dart';
import 'app_card.dart';
import 'message_banner.dart';

/// Wraps [text] in a left-to-right isolate, so numbers and ₪ amounts read
/// correctly inside Hebrew text.
String ltr(String text) => '\u2066$text\u2069';

/// Wraps a value with a unit in words, such as "15.0 kWh/100 km", in an
/// isolate that takes the direction of the unit's language: the number
/// comes first in Hebrew too.
String isolated(String text) => '\u2068$text\u2069';

/// Centred content with the design system's maximum width, as on every
/// CarCare screen.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
      child: child,
    ),
  );
}

/// Loading indicator with a screen-reader label (NFR-12).
class RecordsLoadingView extends StatelessWidget {
  const RecordsLoadingView({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: CircularProgressIndicator(
        key: const Key('records.loading'),
        semanticsLabel: AppLocalizations.of(context).recordsLoading,
      ),
    ),
  );
}

/// Loading failure with retry (NFR-12).
class RecordsErrorView extends StatelessWidget {
  const RecordsErrorView({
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
          key: const Key('records.loadError'),
          message: l10n.recordsLoadFailed(l10n.dataFailureMessage(failure)),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppSecondaryButton(
          key: const Key('records.retry'),
          label: l10n.commonRetry,
          icon: Icons.refresh,
          onPressed: onRetry,
        ),
      ],
    );
  }
}

/// A clear empty state with an icon, text and an optional action.
class RecordsEmptyState extends StatelessWidget {
  const RecordsEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.actionKey,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 32, color: scheme.onPrimaryContainer),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Semantics(
            header: true,
            child: Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            body,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.lg),
            AppPrimaryButton(
              key: actionKey,
              label: actionLabel!,
              icon: Icons.add,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

/// A short text label (source, full/partial tank, …). Meaning is carried by
/// the text, never by colour alone (NFR-07).
class RecordTag extends StatelessWidget {
  const RecordTag({
    super.key,
    required this.label,
    this.icon,
    this.emphasis = false,
  });

  final String label;
  final IconData? icon;

  /// Electric-blue container instead of the neutral one.
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = emphasis
        ? scheme.primaryContainer
        : scheme.surfaceContainerHighest;
    final foreground = emphasis
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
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
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: AppSpacing.xs),
          ],
          Flexible(
            child: Text(
              label,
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

/// A label and a value on one row, read as one item by screen readers.
class LabeledValue extends StatelessWidget {
  const LabeledValue({
    super.key,
    required this.label,
    required this.value,
    this.isLtr = false,
    this.valueStyle,
  });

  final String label;
  final String value;

  /// Numbers are shown left-to-right inside Hebrew text.
  final bool isLtr;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Flexible(
              child: Text(
                isLtr ? ltr(value) : value,
                textAlign: TextAlign.end,
                style: valueStyle ?? theme.textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A calendar date field with a picker, a required mark and an error shown
/// under the field (validated with the form).
class RecordDateField extends FormField<DateTime> {
  RecordDateField({
    super.key,
    required String fieldKey,
    required String label,
    required DateTime? value,
    required ValueChanged<DateTime?> onChanged,
    required String? Function(DateTime?) validator,
    required bool enabled,
    DateTime? firstDate,
    DateTime? lastDate,
  }) : super(
         initialValue: value,
         validator: validator,
         autovalidateMode: AutovalidateMode.onUserInteractionIfError,
         builder: (state) {
           final context = state.context;
           final l10n = AppLocalizations.of(context);
           final date = state.value;
           Future<void> pick() async {
             // Otherwise the text field focused before the picker gets
             // focus back when it closes and the keyboard reopens over the
             // form (QA UX-01).
             FocusManager.instance.primaryFocus?.unfocus();
             final now = DateTime.now();
             final picked = await showDatePicker(
               context: context,
               initialDate: date ?? now,
               firstDate: firstDate ?? DateTime(1950),
               lastDate: lastDate ?? DateTime(now.year + 30),
               helpText: label,
             );
             if (picked != null) {
               state.didChange(picked);
               onChanged(picked);
             }
           }

           return Padding(
             padding: const EdgeInsets.only(bottom: AppSpacing.lg),
             child: Semantics(
               button: true,
               label: label,
               value: date == null
                   ? l10n.recordDateNotSet
                   : l10n.formatDate(date),
               onTap: enabled ? pick : null,
               excludeSemantics: true,
               child: InkWell(
                 key: Key(fieldKey),
                 borderRadius: const BorderRadius.all(
                   Radius.circular(AppRadii.input),
                 ),
                 onTap: enabled ? pick : null,
                 child: InputDecorator(
                   isEmpty: false,
                   decoration: InputDecoration(
                     labelText: label,
                     enabled: enabled,
                     errorText: state.errorText,
                     prefixIcon: const Icon(Icons.event_outlined),
                   ),
                   child: Text(
                     date == null
                         ? l10n.recordDateNotSet
                         : l10n.formatDate(date),
                   ),
                 ),
               ),
             ),
           );
         },
       );
}

/// A time-of-day field with a picker, like [RecordDateField].
class RecordTimeField extends FormField<TimeOfDay> {
  RecordTimeField({
    super.key,
    required String fieldKey,
    required String label,
    required TimeOfDay value,
    required ValueChanged<TimeOfDay> onChanged,
    required String? Function(TimeOfDay?) validator,
    required bool enabled,
  }) : super(
         initialValue: value,
         validator: validator,
         autovalidateMode: AutovalidateMode.onUserInteractionIfError,
         builder: (state) {
           final context = state.context;
           final l10n = AppLocalizations.of(context);
           final time = state.value!;
           final text = l10n.formatTime(time.hour, time.minute);
           Future<void> pick() async {
             FocusManager.instance.primaryFocus?.unfocus();
             final picked = await showTimePicker(
               context: context,
               initialTime: time,
               helpText: label,
               builder: (context, child) => MediaQuery(
                 data: MediaQuery.of(context)
                     .copyWith(alwaysUse24HourFormat: true),
                 child: child!,
               ),
             );
             if (picked != null) {
               // First the form's value: validating uses it.
               onChanged(picked);
               state.didChange(picked);
             }
           }

           return Padding(
             padding: const EdgeInsets.only(bottom: AppSpacing.lg),
             child: Semantics(
               button: true,
               label: label,
               value: text,
               onTap: enabled ? pick : null,
               excludeSemantics: true,
               child: InkWell(
                 key: Key(fieldKey),
                 borderRadius: const BorderRadius.all(
                   Radius.circular(AppRadii.input),
                 ),
                 onTap: enabled ? pick : null,
                 child: InputDecorator(
                   isEmpty: false,
                   decoration: InputDecoration(
                     labelText: label,
                     enabled: enabled,
                     errorText: state.errorText,
                     prefixIcon: const Icon(Icons.schedule_outlined),
                   ),
                   child: Text(text),
                 ),
               ),
             ),
           );
         },
       );
}

/// Asks before a destructive action (delete). Returns `true` only when the
/// user confirmed; Cancel and dismissing keep everything.
Future<bool> confirmDestructive(
  BuildContext context, {
  required Key key,
  required String title,
  required String body,
  required String confirmLabel,
}) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: key,
      icon: const Icon(Icons.delete_outline),
      title: Text(title),
      content: SingleChildScrollView(child: Text(body)),
      actions: [
        TextButton(
          key: const Key('confirm.cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('confirm.ok'),
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// A section card with a header, used on the record screens.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.titleMedium),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          child,
        ],
      ),
    );
  }
}

/// A `TextField.buildCounter` showing "length/limit" for [controller]'s
/// text, where length is counted as `firestore.rules` counts it
/// (TextLimit.storedLength): emoji count 2 or more. Flutter's own counter
/// counts characters as displayed and would disagree with the server.
InputCounterWidgetBuilder storedLengthCounter(
  TextEditingController controller,
  int limit,
) => (context, {required currentLength, required isFocused, maxLength}) {
  final theme = Theme.of(context);
  final length = TextLimit.storedLength(controller.text);
  return Text(
    ltr('$length/$limit'),
    style: theme.textTheme.bodySmall?.copyWith(
      color: length > limit
          ? theme.colorScheme.error
          : theme.colorScheme.onSurfaceVariant,
    ),
  );
};
