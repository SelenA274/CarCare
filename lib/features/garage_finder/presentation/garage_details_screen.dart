import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/links/link_opener.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/record_widgets.dart';
import '../../../shared/widgets/result_snack_bar.dart';
import '../domain/repair_shop.dart';
import '../domain/shop_links.dart';
import 'garage_finder_messages.dart';
import 'widgets.dart';

/// One garage or test centre: details, call, navigation and Google Maps
/// (GRF-SCR-02).
class GarageDetailsScreen extends StatefulWidget {
  const GarageDetailsScreen({
    super.key,
    required this.shop,
    required this.dataDate,
    required this.links,
  });

  final RepairShop shop;
  final DateTime dataDate;
  final LinkOpener links;

  static Route<void> route({
    required RepairShop shop,
    required DateTime dataDate,
    required LinkOpener links,
  }) => MaterialPageRoute<void>(
    builder: (_) =>
        GarageDetailsScreen(shop: shop, dataDate: dataDate, links: links),
  );

  @override
  State<GarageDetailsScreen> createState() => _GarageDetailsScreenState();
}

class _GarageDetailsScreenState extends State<GarageDetailsScreen> {
  bool _isOpening = false;

  Future<void> _run(Future<LinkResult> Function() open) async {
    if (_isOpening) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isOpening = true);
    final result = await open();
    if (!mounted) return;
    setState(() => _isOpening = false);
    switch (result) {
      case LinkResult.opened:
        break;
      case LinkResult.offline:
        showResultSnackBar(
          messenger,
          key: const Key('finder.offline'),
          message: l10n.finderOffline,
          success: false,
        );
      case LinkResult.failed:
        showResultSnackBar(
          messenger,
          key: const Key('finder.openFailed'),
          message: l10n.finderOpenFailed,
          success: false,
        );
    }
  }

  Future<void> _navigate() async {
    final shop = widget.shop;
    final uri = await showModalBottomSheet<Uri>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SingleChildScrollView(
        key: const Key('finder.navigateSheet'),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                AppLocalizations.of(context).finderNavigateWith,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (final (key, name, uri) in [
              ('finder.waze', 'Waze', shop.wazeUri),
              ('finder.googleMaps', 'Google Maps', shop.googleMapsRouteUri),
            ])
              ListTile(
                key: Key(key),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.navigation_outlined),
                title: Text(name),
                onTap: () => Navigator.of(context).pop(uri),
              ),
          ],
        ),
      ),
    );
    if (uri != null && mounted) {
      await _run(() => widget.links.openWeb(uri));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final shop = widget.shop;
    final phone = shop.phone;
    const gap = SizedBox(height: AppSpacing.lg);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.shopKind(shop.kind))),
      body: SafeArea(
        child: ListView(
          key: const Key('finder.details'),
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      isolated(shop.name),
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                  gap,
                  LabeledValue(
                    label: l10n.finderAddress,
                    value: isolated(shop.fullAddress),
                  ),
                  LabeledValue(
                    label: l10n.finderPhone,
                    value: phone ?? l10n.finderNoPhone,
                    isLtr: phone != null,
                  ),
                  if (shop.groups.isNotEmpty) ...[
                    gap,
                    Text(
                      l10n.finderServices,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final group in shop.groups)
                          RecordTag(label: l10n.repairGroup(group)),
                      ],
                    ),
                  ],
                  gap,
                  MessageBanner.info(
                    key: const Key('finder.callFirst'),
                    message: l10n.finderCallFirst,
                    icon: Icons.info_outline,
                  ),
                  gap,
                  if (phone != null) ...[
                    AppPrimaryButton(
                      key: const Key('finder.dial'),
                      label: l10n.finderDial,
                      icon: Icons.call_outlined,
                      onPressed: _isOpening
                          ? null
                          : () => _run(() => widget.links.dial(phone)),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  AppPrimaryButton(
                    key: const Key('finder.navigate'),
                    label: l10n.finderNavigate,
                    icon: Icons.navigation_outlined,
                    onPressed: _isOpening ? null : _navigate,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppSecondaryButton(
                    key: const Key('finder.openMaps'),
                    label: l10n.finderOpenMaps,
                    icon: Icons.map_outlined,
                    onPressed: _isOpening
                        ? null
                        : () => _run(
                            () =>
                                widget.links.openWeb(shop.googleMapsSearchUri),
                          ),
                  ),
                  gap,
                  GarageDataSource(date: widget.dataDate),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
