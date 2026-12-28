import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../app/theme_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/application/action_runner.dart';
import '../../../../shared/files/attachment.dart';
import '../../../../shared/presentation/data_messages.dart';
import '../../../../shared/widgets/message_banner.dart';
import '../../../vehicles/application/garage_services.dart';
import '../../../../app/motion.dart';

/// Shows a record's attachment: a photo inline, a PDF as a document tile
/// that opens in a viewer app (MNT-FR-04).
///
/// Either [bytes] (a file picked in the form, not yet saved) or [path] (a
/// saved file, downloaded privately with the user's token) is given.
class AttachmentView extends StatefulWidget {
  const AttachmentView({
    super.key,
    required this.services,
    required this.type,
    this.bytes,
    this.path,
    this.name,
    this.sizeBytes,
  }) : assert(bytes != null || path != null);

  final GarageServices services;
  final AttachmentType type;
  final Uint8List? bytes;
  final String? path;
  final String? name;
  final int? sizeBytes;

  @override
  State<AttachmentView> createState() => _AttachmentViewState();
}

class _AttachmentViewState extends State<AttachmentView> {
  final ActionRunner _opening = ActionRunner();
  Future<Uint8List>? _image;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(AttachmentView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path || oldWidget.bytes != widget.bytes) {
      _loadImage();
    }
  }

  void _loadImage() {
    final path = widget.path;
    _image = widget.type.isImage && widget.bytes == null && path != null
        ? widget.services.images.load(path)
        : null;
  }

  @override
  void dispose() {
    _opening.dispose();
    super.dispose();
  }

  Future<void> _openDocument() async {
    await _opening.run(() async {
      final bytes =
          widget.bytes ??
          await widget.services.fileStore!.download(widget.path!);
      await widget.services.fileOpener.open(bytes, widget.type);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.type.isImage) return _imageView(l10n);
    return ListenableBuilder(
      listenable: _opening,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DocumentTile(
            name: widget.name ?? l10n.maintenanceAttachmentPdf,
            sizeBytes: widget.sizeBytes ?? widget.bytes?.length,
            busy: _opening.isBusy,
            onOpen: widget.services.fileStore == null && widget.bytes == null
                ? null
                : _openDocument,
          ),
          if (_opening.failure != null) ...[
            const SizedBox(height: AppSpacing.sm),
            MessageBanner.error(
              key: const Key('attachment.openError'),
              message: l10n.maintenanceAttachmentOpenFailed(
                l10n.dataFailureMessage(_opening.failure!),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _imageView(AppLocalizations l10n) {
    final bytes = widget.bytes;
    final Widget child;
    if (bytes != null) {
      child = Image.memory(bytes, fit: BoxFit.cover);
    } else {
      child = FutureBuilder<Uint8List>(
        future: _image,
        builder: (context, snapshot) {
          if (snapshot.hasData && snapshot.data!.isNotEmpty) {
            return Image.memory(
              snapshot.data!,
              fit: BoxFit.cover,
              frameBuilder: fadeInImageFrame,
            );
          }
          if (snapshot.hasError || widget.services.fileStore == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.broken_image_outlined),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      l10n.maintenanceAttachmentLoadFailed,
                      textAlign: TextAlign.center,
                    ),
                    TextButton(
                      key: const Key('attachment.retry'),
                      onPressed: widget.services.fileStore == null
                          ? null
                          : () => setState(_loadImage),
                      child: Text(l10n.commonRetry),
                    ),
                  ],
                ),
              ),
            );
          }
          return const Center(child: CircularProgressIndicator());
        },
      );
    }
    return Semantics(
      image: true,
      label: l10n.maintenanceAttachmentImage,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Container(
          height: 200,
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: child,
        ),
      ),
    );
  }
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile({
    required this.name,
    required this.sizeBytes,
    required this.busy,
    required this.onOpen,
  });

  final String name;
  final int? sizeBytes;
  final bool busy;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final size = sizeBytes;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Row(
        children: [
          Icon(Icons.picture_as_pdf_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (size != null)
                  Text(
                    '\u2066${formatFileSize(size)}\u2069',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          busy
              ? const SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : TextButton.icon(
                  key: const Key('attachment.open'),
                  onPressed: onOpen,
                  icon: const Icon(Icons.open_in_new),
                  label: Text(l10n.maintenanceAttachmentOpen),
                ),
        ],
      ),
    );
  }
}

/// "1.2 MB", "340 KB".
String formatFileSize(int bytes) {
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024).ceil()} KB';
}
