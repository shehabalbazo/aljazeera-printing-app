import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';
import '../../l10n/app_localizations.dart';
import '../print_queue/print_queue_service.dart';

class SharedFilePreviewScreen extends StatefulWidget {
  final Uint8List fileBytes;
  final String fileName;
  final String mimeType;

  const SharedFilePreviewScreen({
    super.key,
    required this.fileBytes,
    required this.fileName,
    required this.mimeType,
  });

  @override
  State<SharedFilePreviewScreen> createState() =>
      _SharedFilePreviewScreenState();
}

class _SharedFilePreviewScreenState extends State<SharedFilePreviewScreen> {
  int _copies = 1;
  bool _isPrinting = false;
  PdfControllerPinch? _pdfController;

  bool get _isPdf => widget.mimeType == 'application/pdf';

  @override
  void initState() {
    super.initState();

    if (_isPdf) {
      _pdfController = PdfControllerPinch(
        document: PdfDocument.openData(widget.fileBytes),
      );
    }
  }

  @override
  void dispose() {
    _pdfController?.dispose();
    super.dispose();
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }

    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }

    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Future<void> _printFile() async {
    if (_isPrinting) return;

    setState(() {
      _isPrinting = true;
    });

    final tr = AppLocalizations.of(context)!;

    try {
      await PrintQueueService.enqueue(
        fileBytes: widget.fileBytes,
        fileName: widget.fileName,
        mimeType: widget.mimeType,
        copies: _copies,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr.sharedFileReceived)));

      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr.sharedFileError)));
    } finally {
      if (mounted) {
        setState(() {
          _isPrinting = false;
        });
      }
    }
  }

  Widget _buildPreview() {
    if (_isPdf) {
      return PdfViewPinch(
        controller: _pdfController!,
        builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
          options: const DefaultBuilderOptions(),
          documentLoaderBuilder: (_) =>
              const Center(child: CircularProgressIndicator()),
          pageLoaderBuilder: (_) =>
              const Center(child: CircularProgressIndicator()),
          errorBuilder: (_, error) =>
              const Center(child: Icon(Icons.error_outline, size: 48)),
        ),
      );
    }

    return InteractiveViewer(
      minScale: 0.5,
      maxScale: 5,
      child: Image.memory(
        widget.fileBytes,
        fit: BoxFit.contain,
        errorBuilder: (_, error, stackTrace) =>
            const Center(child: Icon(Icons.broken_image_outlined, size: 64)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(tr.sharedFileTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: _buildPreview(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr.sharedFileName, style: theme.textTheme.labelMedium),
                  const SizedBox(height: 4),
                  Text(
                    widget.fileName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${tr.sharedFileSize}: '
                    '${_formatFileSize(widget.fileBytes.length)}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Text(tr.copies, style: theme.textTheme.titleSmall),
                      const Spacer(),
                      IconButton(
                        onPressed: _copies > 1
                            ? () => setState(() => _copies--)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text('$_copies', style: theme.textTheme.titleMedium),
                      IconButton(
                        onPressed: _copies < 99
                            ? () => setState(() => _copies++)
                            : null,
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isPrinting ? null : _printFile,
                      icon: _isPrinting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.print),
                      label: Text(tr.printSharedFile),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
