import 'dart:io';
import 'dart:typed_data';
import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';
import '../print_queue/print_queue_service.dart';

class DocumentScannerScreen extends StatefulWidget {
  const DocumentScannerScreen({super.key});

  @override
  State<DocumentScannerScreen> createState() => _DocumentScannerScreenState();
}

class _DocumentScannerScreenState extends State<DocumentScannerScreen> {
  String? _pdfPath;
  Uint8List? _pdfBytes;
  PdfControllerPinch? _pdfController;

  bool _isScanning = false;
  bool _isSending = false;

  int _copies = 1;
  String _paperSize = 'iso_a4_210x297mm';
  int _orientation = 3;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  bool get _isBusy => _isScanning || _isSending;

  @override
  void dispose() {
    _pdfController?.dispose();
    super.dispose();
  }

  Future<void> _scanDocument() async {
    if (_isBusy) return;

    setState(() => _isScanning = true);

    try {
      final result = await CunningDocumentScanner.scanDocuments(
        noOfPages: 20,
        scannerSource: ScannerSource.camera,
        output: ScanOutput.imagesAndPdf,
      );

      if (!mounted) return;

      final path = result?.pdf;

      if (path == null || path.isEmpty) {
        return;
      }

      final file = File(path);
      final bytes = await file.readAsBytes();

      if (!mounted) return;

      if (bytes.length < 5 || String.fromCharCodes(bytes.take(5)) != '%PDF-') {
        _showMessage(
          _isArabic ? 'ملف PDF غير صالح.' : 'Invalid PDF file.',
          isError: true,
        );
        return;
      }

      final oldController = _pdfController;

      setState(() {
        _pdfPath = path;
        _pdfBytes = bytes;
        _pdfController = PdfControllerPinch(
          document: PdfDocument.openData(bytes),
        );
      });

      oldController?.dispose();
    } on CunningDocumentScannerException catch (error) {
      if (mounted) {
        _showMessage(error.message, isError: true);
      }
    } catch (error, stackTrace) {
      debugPrint('Document scanner error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage(
          _isArabic
              ? 'حدث خطأ أثناء مسح المستند.'
              : 'Document scanning failed.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  Future<void> _printDocument() async {
    if (_pdfBytes == null || _isBusy) return;

    setState(() => _isSending = true);

    try {
      await PrintQueueService.enqueue(
        fileBytes: _pdfBytes!,
        fileName: 'Aljazeera_Scanned_Document.pdf',
        mimeType: 'application/pdf',
        copies: _copies,
        paperSize: _paperSize,
        orientation: _orientation,
      );

      if (!mounted) return;

      _showMessage(
        _isArabic
            ? 'تمت إضافة المستند إلى قائمة انتظار الطباعة.'
            : 'Document added to the print queue.',
      );
    } catch (error, stackTrace) {
      debugPrint('Document print queue error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage(
          _isArabic
              ? 'تعذّرت إضافة المستند إلى قائمة الطباعة.'
              : 'Could not add document to the print queue.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    final colors = Theme.of(context).colorScheme;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? colors.error : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isArabic ? 'مسح المستندات' : 'Document Scanner'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              _isArabic
                  ? 'حوّل أوراقك إلى ملفات PDF'
                  : 'Convert paper documents into PDF',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),

            FilledButton.icon(
              onPressed: _isBusy ? null : _scanDocument,
              icon: const Icon(Icons.document_scanner_outlined),
              label: Text(
                _isScanning
                    ? (_isArabic ? 'جارٍ المسح...' : 'Scanning...')
                    : (_isArabic ? 'مسح مستند' : 'Scan Document'),
              ),
            ),

            if (_pdfBytes != null) ...[
              const SizedBox(height: 20),

              Card(
                color: colors.surfaceContainerLow,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.picture_as_pdf, color: Colors.red),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _isArabic ? 'معاينة المستند' : 'Document Preview',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 420,
                        child: PdfViewPinch(
                          key: ValueKey(_pdfPath),
                          controller: _pdfController!,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                initialValue: _paperSize,
                decoration: InputDecoration(
                  labelText: _isArabic ? 'حجم الورق' : 'Paper Size',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'iso_a4_210x297mm',
                    child: Text('A4'),
                  ),
                  DropdownMenuItem(
                    value: 'iso_a5_148x210mm',
                    child: Text('A5'),
                  ),
                  DropdownMenuItem(
                    value: 'na_letter_8.5x11in',
                    child: Text('Letter'),
                  ),
                ],
                onChanged: _isBusy
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _paperSize = value);
                        }
                      },
              ),

              const SizedBox(height: 12),

              DropdownButtonFormField<int>(
                initialValue: _orientation,
                decoration: InputDecoration(
                  labelText: _isArabic ? 'اتجاه الصفحة' : 'Orientation',
                ),
                items: [
                  DropdownMenuItem(
                    value: 3,
                    child: Text(_isArabic ? 'عمودي' : 'Portrait'),
                  ),
                  DropdownMenuItem(
                    value: 4,
                    child: Text(_isArabic ? 'أفقي' : 'Landscape'),
                  ),
                ],
                onChanged: _isBusy
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _orientation = value);
                        }
                      },
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(child: Text(_isArabic ? 'عدد النسخ' : 'Copies')),
                  IconButton(
                    onPressed: _isBusy || _copies <= 1
                        ? null
                        : () => setState(() => _copies--),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text('$_copies'),
                  IconButton(
                    onPressed: _isBusy || _copies >= 99
                        ? null
                        : () => setState(() => _copies++),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              FilledButton.icon(
                onPressed: _isBusy ? null : _printDocument,
                icon: _isSending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print),
                label: Text(
                  _isSending
                      ? (_isArabic ? 'جارٍ الإرسال...' : 'Sending...')
                      : (_isArabic ? 'إرسال للطباعة' : 'Send to Print'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
