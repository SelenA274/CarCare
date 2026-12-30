import 'package:flutter/material.dart';

import '../../../app/motion.dart';
import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/station.dart';
import 'station_style.dart';

/// Fuel, charging or both; at least one (FSF-FR-03). One highlight slides
/// to the chosen kind and stretches over both.
class StationKindSelector extends StatelessWidget {
  const StationKindSelector({
    super.key,
    required this.kinds,
    required this.onChanged,
  });

  final Set<StationKind> kinds;
  final ValueChanged<Set<StationKind>> onChanged;

  static double heightOf(BuildContext context) {
    final text = scaledText(context, 24) + AppSpacing.lg;
    return text < AppSizes.minTouchTarget ? AppSizes.minTouchTarget : text;
  }

  void _toggle(StationKind kind) {
    final next = {...kinds};
    if (!next.remove(kind)) next.add(kind);
    if (next.isEmpty) return;
    AppHaptics.select();
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final hasFuel = kinds.contains(StationKind.fuel);
    final hasCharging = kinds.contains(StationKind.charging);
    final duration = AppMotion.of(context, AppMotion.standard);
    const inset = 4.0;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.stationKindsLabel,
      child: Material(
        key: const Key('station.kinds'),
        color: scheme.surface,
        elevation: stationFloatingElevation,
        shadowColor: stationShadow,
        shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: heightOf(context),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final half = constraints.maxWidth / 2;
              return Stack(
                children: [
                  AnimatedPositionedDirectional(
                    key: const Key('station.kindIndicator'),
                    duration: duration,
                    curve: AppMotion.enter,
                    start: hasFuel ? inset : half + inset / 2,
                    end: hasCharging ? inset : half + inset / 2,
                    top: inset,
                    bottom: inset,
                    child: AnimatedContainer(
                      duration: duration,
                      curve: AppMotion.enter,
                      decoration: ShapeDecoration(
                        shape: const StadiumBorder(),
                        gradient: LinearGradient(
                          begin: AlignmentDirectional.centerStart,
                          end: AlignmentDirectional.centerEnd,
                          colors: [
                            (hasFuel ? StationKind.fuel : StationKind.charging)
                                .container(scheme),
                            (hasCharging
                                    ? StationKind.charging
                                    : StationKind.fuel)
                                .container(scheme),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _Half(
                          kind: StationKind.fuel,
                          label: l10n.stationKindFuel,
                          icon: hasFuel
                              ? Icons.local_gas_station
                              : Icons.local_gas_station_outlined,
                          selected: hasFuel,
                          onTap: () => _toggle(StationKind.fuel),
                        ),
                      ),
                      Expanded(
                        child: _Half(
                          kind: StationKind.charging,
                          label: l10n.stationKindCharging,
                          icon: hasCharging
                              ? Icons.ev_station
                              : Icons.ev_station_outlined,
                          selected: hasCharging,
                          onTap: () => _toggle(StationKind.charging),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Half extends StatelessWidget {
  const _Half({
    required this.kind,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final StationKind kind;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return MergeSemantics(
      child: Semantics(
        button: true,
        checked: selected,
        child: InkWell(
          key: Key('station.kind.${kind.name}'),
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: selected
                        ? kind.accent(scheme)
                        : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: selected
                          ? scheme.onSurface
                          : scheme.onSurfaceVariant,
                      fontWeight: selected
                          ? AppFontWeights.strong
                          : AppFontWeights.medium,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
