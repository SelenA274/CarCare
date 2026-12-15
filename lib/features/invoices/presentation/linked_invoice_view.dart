import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../app/theme_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/data/data_failure.dart';
import '../../../shared/presentation/data_messages.dart';
import '../../../shared/widgets/app_buttons.dart';
import '../../../shared/widgets/message_banner.dart';
import '../../maintenance/presentation/widgets/attachment_view.dart';
import '../../vehicles/application/garage_services.dart';
import '../domain/invoice.dart';

/// The original invoice of a maintenance record created from one
/// (MNT US03 AC4, INV-FR-06).
///
/// The invoice is read through the owner-only rules and shown only when it
/// is approved, linked to this record and its file is in the invoice's own
/// folder. The file is downloaded privately with the user's token: a photo
/// is shown in the app (full screen with zoom), a PDF opens in a viewer
/// app like other attachments. No public link is created.
class LinkedInvoiceView extends StatefulWidget {
  const LinkedInvoiceView({
    super.key,
    required this.services,
    required this.ownerId,
    required this.vehicleId,
    required this.invoiceId,
    required this.recordId,
  });

  final GarageServices services;
  final String ownerId;
  final String vehicleId;
  final String invoiceId;
  final String recordId;

  @override
  State<LinkedInvoiceView> createState() => _LinkedInvoiceViewState();
}

class _LinkedInvoiceViewState extends State<LinkedInvoiceView> {
  Future<InvoiceFile>? _file;

  bool get _isAvailable =>
      widget.services.invoices != null && widget.services.fileStore != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(LinkedInvoiceView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.invoiceId != widget.invoiceId ||
        oldWidget.recordId != widget.recordId) {
      _load();
    }
  }

  void _load() {
    _file = _isAvailable
        ? widget.services.invoices!.linkedFile(
            ownerId: widget.ownerId,
            vehicleId: widget.vehicleId,
            invoiceId: widget.invoiceId,
            recordId: widget.recordId,
          )
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!_isAvailable) {
      return MessageBanner.info(
        key: const Key('invoice.original.unavailable'),
        message: l10n.invoiceOriginalStorageUnavailable,
        icon: Icons.cloud_off_outlined,
      );
    }
    return FutureBuilder<InvoiceFile>(
      future: _file,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          final error = snapshot.error;
          final failure = error is DataException
              ? error.failure
              : DataFailure.unknown;
          if (failure == DataFailure.notFound) {
            return MessageBanner.info(
              key: const Key('invoice.original.missing'),
              message: l10n.invoiceOriginalMissing,
              icon: Icons.link_off,
            );
          }
          return _LoadFailed(
            message: l10n.invoiceOriginalLoadFailed(
              l10n.dataFailureMessage(failure),
            ),
            onRetry: () => setState(_load),
          );
        }
        final file = snapshot.data;
        if (file == null) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: l10n.invoiceOriginalLoading,
              ),
            ),
          );
        }
        if (file.type.isImage) {
          return _InvoiceImage(
            key: ValueKey(file.path),
            services: widget.services,
            path: file.path,
          );
        }
        return AttachmentView(
          key: const Key('invoice.original.document'),
          services: widget.services,
          type: file.type,
          path: file.path,
          name: file.name,
          sizeBytes: file.sizeBytes,
        );
      },
    );
  }
}

class _LoadFailed extends StatelessWidget {
  const _LoadFailed({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MessageBanner.error(
          key: const Key('invoice.original.error'),
          message: message,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppSecondaryButton(
          key: const Key('invoice.original.retry'),
          label: AppLocalizations.of(context).commonRetry,
          icon: Icons.refresh,
          onPressed: onRetry,
        ),
      ],
    );
  }
}

/// The invoice photo, uncropped, with a button to view it full screen.
class _InvoiceImage extends StatefulWidget {
  const _InvoiceImage({super.key, required this.services, required this.path});

  final GarageServices services;
  final String path;

  @override
  State<_InvoiceImage> createState() => _InvoiceImageState();
}

class _InvoiceImageState extends State<_InvoiceImage> {
  late Future<Uint8List> _bytes = widget.services.images.load(widget.path);

  void _reload() {
    _bytes = widget.services.images.load(widget.path);
  }

  void _open(Uint8List bytes) =>
      Navigator.of(context).push(InvoiceImageViewerScreen.route(bytes));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (snapshot.hasError || (bytes != null && bytes.isEmpty)) {
          return _LoadFailed(
            message: l10n.invoiceOriginalLoadFailed(
              l10n.dataFailureMessage(
                snapshot.error is DataException
                    ? (snapshot.error! as DataException).failure
                    : DataFailure.unknown,
              ),
            ),
            onRetry: () => setState(_reload),
          );
        }
        final theme = Theme.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Its own node (not merged into the section title); the
            // button below is the accessible way to open it.
            Semantics(
              container: true,
              image: true,
              label: l10n.invoiceOriginalImage,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.card),
                child: Container(
                  key: const Key('invoice.original.image'),
                  height: 240,
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: bytes == null
                      ? Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: l10n.invoiceOriginalLoading,
                          ),
                        )
                      : GestureDetector(
                          excludeFromSemantics: true,
                          onTap: () => _open(bytes),
                          child: Image.memory(
                            bytes,
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppSecondaryButton(
              key: const Key('invoice.original.view'),
              label: l10n.invoiceViewOriginal,
              icon: Icons.zoom_in,
              onPressed: bytes == null ? null : () => _open(bytes),
            ),
          ],
        );
      },
    );
  }
}

/// The invoice photo full screen, with pinch to zoom. The image stays in
/// memory only.
class InvoiceImageViewerScreen extends StatelessWidget {
  const InvoiceImageViewerScreen({super.key, required this.bytes});

  final Uint8List bytes;

  static Route<void> route(Uint8List bytes) => MaterialPageRoute<void>(
    builder: (_) => InvoiceImageViewerScreen(bytes: bytes),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      key: const Key('invoice.viewer'),
      appBar: AppBar(title: Text(l10n.maintenanceInvoiceOriginal)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 6,
                child: Center(
                  child: Image.memory(
                    bytes,
                    fit: BoxFit.contain,
                    semanticLabel: l10n.invoiceOriginalImage,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                l10n.invoiceViewerZoomHint,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
