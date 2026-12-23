import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../app/theme_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/brand/car_care_logo.dart';
import '../../application/garage_services.dart';
import '../../../../app/motion.dart';

/// A vehicle's photo, loaded privately as bytes, or a car symbol when the
/// vehicle has none.
class VehicleImage extends StatefulWidget {
  const VehicleImage({
    super.key,
    required this.loader,
    required this.imagePath,
    required this.semanticsLabel,
    this.bytes,
    this.height = 200,
  });

  final VehicleImageLoader loader;

  /// Saved image to show, or `null`.
  final String? imagePath;

  /// A newly chosen, not yet saved image; shown instead of [imagePath].
  final Uint8List? bytes;
  final String semanticsLabel;
  final double height;

  @override
  State<VehicleImage> createState() => _VehicleImageState();
}

class _VehicleImageState extends State<VehicleImage> {
  Future<Uint8List>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(VehicleImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath) _load();
  }

  void _load() {
    final path = widget.imagePath;
    _future = path != null && widget.loader.isAvailable
        ? widget.loader.load(path)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bytes = widget.bytes;

    Widget content;
    if (bytes != null) {
      content = _photo(bytes);
    } else if (_future == null) {
      content = _placeholder(scheme);
    } else {
      content = FutureBuilder<Uint8List>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasData && snapshot.data!.isNotEmpty) {
            return _photo(snapshot.data!);
          }
          if (snapshot.hasError) return _error(context, scheme);
          return const Center(child: CircularProgressIndicator());
        },
      );
    }

    return Semantics(
      image: true,
      label: widget.semanticsLabel,
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.card)),
        child: Container(
          height: widget.height,
          width: double.infinity,
          color: scheme.surfaceContainerHighest,
          child: content,
        ),
      ),
    );
  }

  Widget _photo(Uint8List bytes) => Image.memory(
    bytes,
    fit: BoxFit.cover,
    excludeFromSemantics: true,
    gaplessPlayback: true,
    frameBuilder: fadeInImageFrame,
    errorBuilder: (context, _, _) =>
        _error(context, Theme.of(context).colorScheme),
  );

  Widget _placeholder(ColorScheme scheme) => ExcludeSemantics(
    child: Center(
      child: CarSymbol(height: 40, bodyColor: scheme.onSurfaceVariant),
    ),
  );

  Widget _error(BuildContext context, ColorScheme scheme) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_outlined, color: scheme.onSurfaceVariant),
          const SizedBox(height: AppSpacing.sm),
          Text(
            AppLocalizations.of(context).vehicleImageLoadFailed,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (widget.imagePath != null && widget.bytes == null)
            TextButton(
              key: const Key('vehicleImage.retry'),
              onPressed: () => setState(_load),
              child: Text(AppLocalizations.of(context).commonRetry),
            ),
        ],
      ),
    ),
  );
}
