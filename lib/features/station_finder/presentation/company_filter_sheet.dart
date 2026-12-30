import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/record_widgets.dart';

/// Chooses one or more [companies] (FSF-FR-08). Returns the choice, or
/// `null` when the sheet was closed without applying it.
Future<Set<String>?> showCompanyFilter(
  BuildContext context, {
  required List<String> companies,
  required Set<String> selected,
}) => showModalBottomSheet<Set<String>>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _CompanySheet(companies: companies, selected: selected),
);

class _CompanySheet extends StatefulWidget {
  const _CompanySheet({required this.companies, required this.selected});

  final List<String> companies;
  final Set<String> selected;

  @override
  State<_CompanySheet> createState() => _CompanySheetState();
}

class _CompanySheetState extends State<_CompanySheet> {
  late final Set<String> _selected = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const inset = EdgeInsets.symmetric(horizontal: AppSpacing.lg);
    return Column(
      key: const Key('station.companySheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: inset,
          child: Semantics(
            header: true,
            child: Text(
              l10n.stationCompanyTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: widget.companies.length,
            itemBuilder: (context, index) {
              final company = widget.companies[index];
              return CheckboxListTile(
                key: Key('station.company.$company'),
                contentPadding: inset,
                title: Text(isolated(company)),
                value: _selected.contains(company),
                onChanged: (chosen) => setState(
                  () => chosen!
                      ? _selected.add(company)
                      : _selected.remove(company),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              AppPrimaryButton(
                key: const Key('station.companyApply'),
                label: l10n.stationCompanyApply,
                onPressed: () => Navigator.of(context).pop(_selected),
              ),
              if (_selected.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                AppSecondaryButton(
                  key: const Key('station.companyClear'),
                  label: l10n.finderClearFilter,
                  onPressed: () => setState(_selected.clear),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
