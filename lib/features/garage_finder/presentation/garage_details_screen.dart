import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/links/link_opener.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../../shared/widgets/open_links.dart';
import '../../../shared/widgets/record_widgets.dart';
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

class _GarageDetailsScreenState extends State<GarageDetailsScreen>
    with OpensLinks {
  @override
  String openFailedMessage(AppLocalizations l10n) => l10n.finderOpenFailed;

  Future<void> _navigate() => navigateWith(
    widget.links,
    waze: widget.shop.wazeUri,
    googleMaps: widget.shop.googleMapsRouteUri,
  );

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
                      onPressed: isOpening
                          ? null
                          : () => openLink(() => widget.links.dial(phone)),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  AppPrimaryButton(
                    key: const Key('finder.navigate'),
                    label: l10n.finderNavigate,
                    icon: Icons.navigation_outlined,
                    onPressed: isOpening ? null : _navigate,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppSecondaryButton(
                    key: const Key('finder.openMaps'),
                    label: l10n.finderOpenMaps,
                    icon: Icons.map_outlined,
                    onPressed: isOpening
                        ? null
                        : () => openLink(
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
