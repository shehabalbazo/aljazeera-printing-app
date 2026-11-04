import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdfx/pdfx.dart';

import '../../printer_scanner/ipp_print_service.dart';

class GeneralPrintScreen extends StatefulWidget {
  const GeneralPrintScreen({super.key});

  @override
  State<GeneralPrintScreen> createState() => _GeneralPrintScreenState();
}

class _GeneralPrintScreenState extends State<GeneralPrintScreen> {
  PlatformFile? _selectedFile;
  Uint8List? _selectedBytes;
  String? _mimeType;

  PdfControllerPinch? _pdfController;
  int? _pdfPageCount;

  String _paperSize = 'iso_a4_210x297mm';
  int _orientation = 3;
  int _copies = 1;

  bool _isSending = false;
  bool _isPicking = false;

  bool get _isImage => _mimeType == 'image/jpeg' || _mimeType == 'image/png';

  bool get _isPdf => _mimeType == 'application/pdf';

  bool get _isBusy => _isSending || _isPicking;

  bool get _canPrint =>
      _selectedFile != null &&
      _selectedBytes != null &&
      _selectedBytes!.isNotEmpty &&
      (_isImage || _isPdf);

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  String get _fileTypeLabel {
    if (_isPdf) return 'PDF';
    if (_mimeType == 'image/png') return 'PNG';
    if (_mimeType == 'image/jpeg') return 'JPEG';
    return _isArabic ? 'غير معروف' : 'Unknown';
  }

  @override
  void dispose() {
    _pdfController?.dispose();
    super.dispose();
  }

  void _setSelectedFile({
    required PlatformFile file,
    required Uint8List bytes,
    required String mimeType,
  }) {
    final oldController = _pdfController;

    setState(() {
      _selectedFile = file;
      _selectedBytes = bytes;
      _mimeType = mimeType;
      _pdfPageCount = null;
      _pdfController = mimeType == 'application/pdf'
          ? PdfControllerPinch(document: PdfDocument.openData(bytes))
          : null;
    });

    oldController?.dispose();
  }

  Future<void> _pickFile() async {
    if (_isBusy) return;

    setState(() => _isPicking = true);

    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'],
        withData: true,
      );

      if (!mounted || result == null || result.files.isEmpty) return;

      final file = result.files.single;
      final bytes = file.bytes;
      final extension = (file.extension ?? '').toLowerCase();

      final mimeType = switch (extension) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        'jpg' || 'jpeg' => 'image/jpeg',
        _ => null,
      };

      if (mimeType == null || bytes == null || bytes.isEmpty) {
        _showMessage(
          _isArabic
              ? 'تعذّرت قراءة الملف المحدد.'
              : 'Could not read the selected file.',
          isError: true,
        );
        return;
      }

      if (mimeType == 'application/pdf' &&
          (bytes.length < 5 ||
              String.fromCharCodes(bytes.take(5)) != '%PDF-')) {
        _showMessage(
          _isArabic ? 'ملف PDF غير صالح.' : 'Invalid PDF file.',
          isError: true,
        );
        return;
      }

      _setSelectedFile(file: file, bytes: bytes, mimeType: mimeType);
    } catch (error, stackTrace) {
      debugPrint('File selection error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage(
          _isArabic
              ? 'حدث خطأ أثناء اختيار الملف.'
              : 'An error occurred while selecting the file.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPicking = false);
      }
    }
  }

  Future<void> _pickImageFromGallery() async {
    if (_isBusy) return;

    setState(() => _isPicking = true);

    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);

      if (!mounted || picked == null) return;

      final bytes = await picked.readAsBytes();

      if (bytes.isEmpty) {
        _showMessage(
          _isArabic ? 'تعذّرت قراءة الصورة.' : 'Could not read the image.',
          isError: true,
        );
        return;
      }

      final extension = picked.path.split('.').last.toLowerCase();
      final mimeType = extension == 'png' ? 'image/png' : 'image/jpeg';

      _setSelectedFile(
        file: PlatformFile(
          name: picked.name,
          size: bytes.length,
          bytes: bytes,
          path: picked.path,
        ),
        bytes: bytes,
        mimeType: mimeType,
      );
    } catch (error, stackTrace) {
      debugPrint('Gallery selection error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage(
          _isArabic
              ? 'حدث خطأ أثناء اختيار الصورة.'
              : 'An error occurred while selecting the image.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPicking = false);
      }
    }
  }

  Future<void> _printSelected() async {
    if (!_canPrint || _isBusy) return;

    final file = _selectedFile!;
    final bytes = _selectedBytes!;
    final mimeType = _mimeType!;

    setState(() => _isSending = true);

    try {
      final bool success;

      if (mimeType == 'application/pdf') {
        success = await IppPrintService.printPdf(
          pdfBytes: bytes,
          jobName: 'Aljazeera Print - ${file.name}',
          copies: _copies,
          paperSize: _paperSize,
          orientation: _orientation,
        );
      } else {
        success = await IppPrintService.printImage(
          imageBytes: bytes,
          mimeType: mimeType,
          jobName: 'Aljazeera Print - ${file.name}',
          copies: _copies,
          paperSize: _paperSize,
          orientation: _orientation,
        );
      }

      if (!mounted) return;

      _showMessage(
        success
            ? (_isArabic
                  ? 'تم إرسال الملف إلى خادم الطباعة.'
                  : 'File sent to the print server.')
            : (_isArabic
                  ? 'فشل إرسال الملف. تحقق من اتصال الخادم.'
                  : 'Failed to send the file. Check the server connection.'),
        isError: !success,
      );
    } catch (error, stackTrace) {
      debugPrint('Print error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        _showMessage(
          _isArabic
              ? 'حدث خطأ أثناء إرسال الملف.'
              : 'An error occurred while sending the file.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  void _clearSelection() {
    if (_isBusy) return;

    final oldController = _pdfController;

    setState(() {
      _selectedFile = null;
      _selectedBytes = null;
      _mimeType = null;
      _pdfController = null;
      _pdfPageCount = null;
    });

    oldController?.dispose();
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    final colors = Theme.of(context).colorScheme;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? colors.error : null,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }

    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isArabic ? 'طباعة الملفات والصور' : 'Print File or Image'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              _isArabic ? 'مركز الطباعة' : 'Print Center',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _isArabic
                  ? 'اختر مستند PDF أو صورة، ثم اضبط إعدادات الطباعة.'
                  : 'Select a PDF or image and configure print settings.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),

            OutlinedButton.icon(
              onPressed: _isBusy ? null : _pickFile,
              icon: const Icon(Icons.folder_open_rounded),
              label: Text(
                _isPicking
                    ? (_isArabic ? 'جارٍ فتح الملفات...' : 'Opening files...')
                    : (_isArabic ? 'استعراض الملفات' : 'Browse files'),
              ),
            ),
            const SizedBox(height: 10),

            OutlinedButton.icon(
              onPressed: _isBusy ? null : _pickImageFromGallery,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(
                _isArabic
                    ? 'اختيار صورة من المعرض'
                    : 'Choose image from gallery',
              ),
            ),
            const SizedBox(height: 20),

            Card(
              margin: EdgeInsets.zero,
              elevation: 0,
              color: colors.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: colors.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _selectedFile == null
                    ? _buildEmptyState(theme, colors)
                    : _buildSelectedFile(theme, colors),
              ),
            ),

            const SizedBox(height: 20),

            _buildPrintSettings(theme),

            const SizedBox(height: 20),

            FilledButton.icon(
              onPressed: _canPrint && !_isBusy ? _printSelected : null,
              icon: _isSending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.print_rounded),
              label: Text(
                _isSending
                    ? (_isArabic ? 'جارٍ الإرسال...' : 'Sending...')
                    : (_isArabic ? 'إرسال للطباعة' : 'Send to print'),
              ),
            ),
            const SizedBox(height: 12),

            Text(
              _isArabic
                  ? 'المعاينة لا تغيّر الملف الأصلي. تطبيق إعدادات الورق والاتجاه والنسخ يعتمد على دعم خادم الطباعة.'
                  : 'Preview does not change the original file. Applying paper, orientation and copies depends on print server support.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, ColorScheme colors) {
    return Column(
      children: [
        Icon(
          Icons.insert_drive_file_outlined,
          size: 52,
          color: colors.onSurfaceVariant,
        ),
        const SizedBox(height: 12),
        Text(
          _isArabic ? 'لم يتم اختيار ملف' : 'No file selected',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          _isArabic
              ? 'اختر ملفًا من جهازك للبدء.'
              : 'Choose a file from your device to get started.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildSelectedFile(ThemeData theme, ColorScheme colors) {
    final file = _selectedFile!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              _isPdf ? Icons.picture_as_pdf_rounded : Icons.image_outlined,
              color: _isPdf ? colors.error : colors.primary,
              size: 28,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _isArabic ? 'الملف المحدد' : 'Selected file',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              onPressed: _isBusy ? null : _clearSelection,
              tooltip: _isArabic ? 'إزالة الملف' : 'Remove file',
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),

        if (_isPdf && _pdfController != null) ...[
          const SizedBox(height: 12),
          Container(
            height: 420,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: PdfViewPinch(
              key: ValueKey(file.name),
              controller: _pdfController!,
              onDocumentLoaded: (document) {
                if (!mounted) return;
                setState(() => _pdfPageCount = document.pagesCount);
              },
              onDocumentError: (error) {
                debugPrint('PDF preview error: $error');
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.picture_as_pdf_outlined, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _pdfPageCount == null
                      ? (_isArabic
                            ? 'جارٍ تحميل صفحات PDF...'
                            : 'Loading PDF pages...')
                      : (_isArabic
                            ? 'عدد الصفحات: $_pdfPageCount'
                            : 'Pages: $_pdfPageCount'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],

        if (_isImage && _selectedBytes != null) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              _selectedBytes!,
              fit: BoxFit.contain,
              height: 240,
              width: double.infinity,
              errorBuilder: (context, error, stackTrace) {
                return SizedBox(
                  height: 100,
                  child: Center(
                    child: Text(
                      _isArabic
                          ? 'تعذّرت معاينة الصورة'
                          : 'Image preview unavailable',
                    ),
                  ),
                );
              },
            ),
          ),
        ],

        const SizedBox(height: 12),
        Text(
          file.name,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _infoChip(
              icon: Icons.description_outlined,
              label: _fileTypeLabel,
              colors: colors,
            ),
            _infoChip(
              icon: Icons.storage_outlined,
              label: _formatFileSize(file.size),
              colors: colors,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPrintSettings(ThemeData theme) {
    final colors = theme.colorScheme;

    return Card(
      elevation: 0,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isArabic ? 'إعدادات الطباعة' : 'Print settings',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),

            DropdownButtonFormField<String>(
              value: _paperSize,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: _isArabic ? 'حجم الورق' : 'Paper size',
                border: const OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem(
                  value: 'iso_a4_210x297mm',
                  child: const Text('A4'),
                ),
                DropdownMenuItem(
                  value: 'iso_a5_148x210mm',
                  child: const Text('A5'),
                ),
                DropdownMenuItem(
                  value: 'na_letter_8.5x11in',
                  child: const Text('Letter'),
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

            const SizedBox(height: 16),

            DropdownButtonFormField<int>(
              value: _orientation,
              decoration: InputDecoration(
                labelText: _isArabic ? 'اتجاه الصفحة' : 'Orientation',
                border: const OutlineInputBorder(),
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

            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: Text(
                    _isArabic ? 'عدد النسخ' : 'Copies',
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                IconButton(
                  onPressed: _isBusy || _copies <= 1
                      ? null
                      : () => setState(() => _copies--),
                  tooltip: _isArabic ? 'تقليل العدد' : 'Decrease copies',
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                SizedBox(
                  width: 36,
                  child: Text(
                    '$_copies',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: _isBusy || _copies >= 99
                      ? null
                      : () => setState(() => _copies++),
                  tooltip: _isArabic ? 'زيادة العدد' : 'Increase copies',
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoChip({
    required IconData icon,
    required String label,
    required ColorScheme colors,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: colors.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(label, style: Theme.of(context).textTheme.labelMedium),
        ],
      ),
    );
  }
}
