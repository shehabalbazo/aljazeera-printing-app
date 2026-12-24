import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../print_queue/print_queue_service.dart';

class IdPhotoGridPreviewScreen extends StatefulWidget {
  final File imageFile;
  final String initialPhotoSize;

  const IdPhotoGridPreviewScreen({
    super.key,
    required this.imageFile,
    this.initialPhotoSize = '3.5x4.5',
  });

  @override
  State<IdPhotoGridPreviewScreen> createState() =>
      _IdPhotoGridPreviewScreenState();
}

class _IdPhotoGridPreviewScreenState extends State<IdPhotoGridPreviewScreen> {
  final List<int> _gridOptions = [2, 4, 6];

  int _selectedCount = 6;
  String _selectedPaper = '10x15';
  late String _selectedPhoto;
  String _orientation = 'portrait';
  bool _isPrinting = false;

  @override
  void initState() {
    super.initState();
    _selectedPhoto = _photoSizes.containsKey(widget.initialPhotoSize)
        ? widget.initialPhotoSize
        : '3.5x4.5';
  }

  static const double _previewPadding = 8;
  static const double _previewGap = 6;

  static const Map<String, _PaperSize> _paperSizes = {
    '10x15': _PaperSize('10 × 15 cm', 10, 15),
    'A4': _PaperSize('A4 — 21 × 29.7 cm', 21, 29.7),
    'A5': _PaperSize('A5 — 14.8 × 21 cm', 14.8, 21),
  };

  static const Map<String, _PhotoSize> _photoSizes = {
    '3.5x4.5': _PhotoSize('3.5 × 4.5 cm', 3.5, 4.5),
    '3x4': _PhotoSize('3 × 4 cm', 3, 4),
    '4x6': _PhotoSize('4 × 6 cm', 4, 6),
    '5x5': _PhotoSize('5 × 5 cm', 5, 5),
    '10x15': _PhotoSize('10 × 15 cm', 10, 15),
  };

  _PaperSize get _paper {
    final base = _paperSizes[_selectedPaper]!;
    if (_orientation == 'portrait') return base;
    return _PaperSize(base.label, base.heightCm, base.widthCm);
  }

  _PhotoSize get _photo => _photoSizes[_selectedPhoto]!;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  int get _columns {
    // Choose the most compact grid that fits the selected physical dimensions.
    final paper = _paper;
    final photo = _photo;
    final gap = 0.2;
    for (final columns in [2, 3, 1]) {
      final rows = (_selectedCount / columns).ceil();
      if (columns * photo.widthCm + (columns - 1) * gap <= paper.widthCm &&
          rows * photo.heightCm + (rows - 1) * gap <= paper.heightCm) {
        return columns;
      }
    }
    return 2;
  }

  bool get _layoutFits {
    final paper = _paper;
    final photo = _photo;
    final columns = _columns;
    final rows = (_selectedCount / columns).ceil();
    const gap = 0.2;
    return columns * photo.widthCm + (columns - 1) * gap <= paper.widthCm &&
        rows * photo.heightCm + (rows - 1) * gap <= paper.heightCm;
  }

  @override
  Widget build(BuildContext context) {
    final tr = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final paper = _paper;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        title: Text(tr.gridPreviewTitle),
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isArabic ? 'عدد الصور' : 'Number of photos',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: _gridOptions.map((count) {
                  return ChoiceChip(
                    label: Text(tr.photosCount(count)),
                    selected: _selectedCount == count,
                    onSelected: (selected) {
                      if (selected) setState(() => _selectedCount = count);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedPaper,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: _isArabic ? 'مقاس الورق' : 'Paper size',
                        border: const OutlineInputBorder(),
                      ),
                      items: _paperSizes.entries
                          .map(
                            (entry) => DropdownMenuItem(
                              value: entry.key,
                              child: Text(
                                entry.value.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null)
                          setState(() => _selectedPaper = value);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'portrait',
                    label: Text(_isArabic ? 'عمودي' : 'Portrait'),
                    icon: const Icon(Icons.stay_current_portrait),
                  ),
                  ButtonSegment(
                    value: 'landscape',
                    label: Text(_isArabic ? 'أفقي' : 'Landscape'),
                    icon: const Icon(Icons.stay_current_landscape),
                  ),
                ],
                selected: {_orientation},
                onSelectionChanged: (selection) {
                  setState(() => _orientation = selection.first);
                },
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Text(
                  _isArabic
                      ? 'الورق: ${paper.widthCm} × ${paper.heightCm} سم  •  الصورة: ${_photo.label}  •  العدد: $_selectedCount'
                      : 'Paper: ${paper.widthCm} × ${paper.heightCm} cm  •  Photo: ${_photo.label}  •  Count: $_selectedCount',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final ratio = paper.widthCm / paper.heightCm;
                    final previewWidth = math.min(
                      constraints.maxWidth,
                      constraints.maxHeight * ratio,
                    );
                    final previewHeight = previewWidth / ratio;
                    final columns = _columns;
                    final rows = (_selectedCount / columns).ceil();

                    return Center(
                      child: SizedBox(
                        width: previewWidth,
                        height: previewHeight,
                        child: Container(
                          padding: const EdgeInsets.all(_previewPadding),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: colors.outlineVariant),
                            boxShadow: [
                              BoxShadow(
                                color: colors.shadow.withValues(alpha: 0.10),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: LayoutBuilder(
                            builder: (context, inner) {
                              final cellWidth =
                                  (inner.maxWidth -
                                      (columns - 1) * _previewGap) /
                                  columns;
                              final cellHeight =
                                  (inner.maxHeight - (rows - 1) * _previewGap) /
                                  rows;
                              final photoRatio =
                                  _photo.widthCm / _photo.heightCm;
                              final photoWidth = math.min(
                                cellWidth,
                                cellHeight * photoRatio,
                              );
                              final photoHeight = photoWidth / photoRatio;

                              return Column(
                                children: List.generate(rows, (row) {
                                  return Expanded(
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        bottom: row == rows - 1
                                            ? 0
                                            : _previewGap,
                                      ),
                                      child: Row(
                                        children: List.generate(columns, (
                                          column,
                                        ) {
                                          final index = row * columns + column;
                                          return Expanded(
                                            child: Padding(
                                              padding: EdgeInsets.only(
                                                right: column == columns - 1
                                                    ? 0
                                                    : _previewGap,
                                              ),
                                              child: index >= _selectedCount
                                                  ? const SizedBox.expand()
                                                  : Center(
                                                      child: SizedBox(
                                                        width: photoWidth,
                                                        height: photoHeight,
                                                        child: ClipRRect(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                2,
                                                              ),
                                                          child: Image.file(
                                                            widget.imageFile,
                                                            fit: BoxFit.cover,
                                                            errorBuilder:
                                                                (
                                                                  _,
                                                                  __,
                                                                  ___,
                                                                ) => Icon(
                                                                  Icons
                                                                      .broken_image_outlined,
                                                                  color: colors
                                                                      .error,
                                                                ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                            ),
                                          );
                                        }),
                                      ),
                                    ),
                                  );
                                }),
                              );
                            },
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (!_layoutFits)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _isArabic
                        ? 'هذا العدد من الصور بهذا المقاس لا يتسع على الورقة المختارة. اختر ورقًا أكبر أو مقاس صورة أصغر أو عددًا أقل.'
                        : 'This photo size and count do not fit on the selected paper. Choose larger paper, smaller photos, or fewer photos.',
                    style: TextStyle(color: colors.error),
                    textAlign: TextAlign.center,
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _isPrinting || !_layoutFits
                    ? null
                    : _showPrintOptions,
                icon: _isPrinting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print_outlined),
                label: Text(
                  _isPrinting
                      ? (_isArabic
                            ? 'جارٍ تجهيز الطباعة...'
                            : 'Preparing print...')
                      : tr.proceedToPrint,
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showPrintOptions() async {
    final colors = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isArabic ? 'خيارات الطباعة' : 'Print options',
                style: Theme.of(
                  sheetContext,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                _isArabic
                    ? 'الورق: ${_paper.widthCm} × ${_paper.heightCm} سم • الصورة: ${_photo.label} • العدد: $_selectedCount'
                    : 'Paper: ${_paper.widthCm} × ${_paper.heightCm} cm • Photo: ${_photo.label} • Count: $_selectedCount',
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _isPrinting
                    ? null
                    : () {
                        Navigator.pop(sheetContext);
                        _printNow();
                      },
                icon: const Icon(Icons.print),
                label: Text(_isArabic ? 'طباعة الآن' : 'Print now'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _showPrintSettings();
                },
                icon: const Icon(Icons.settings_outlined),
                label: Text(_isArabic ? 'ملخص الإعدادات' : 'Settings summary'),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: Text(_isArabic ? 'إلغاء' : 'Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPrintSettings() {
    final colors = Theme.of(context).colorScheme;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.tune),
        title: Text(_isArabic ? 'إعدادات الطباعة' : 'Print settings'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _settingRow(
              Icons.photo_size_select_large,
              _isArabic ? 'حجم الورق' : 'Paper size',
              '${_paper.widthCm} × ${_paper.heightCm} cm',
            ),
            const SizedBox(height: 16),
            _settingRow(
              Icons.photo_library_outlined,
              _isArabic ? 'عدد الصور' : 'Photo count',
              '$_selectedCount',
            ),
            const SizedBox(height: 16),
            _settingRow(
              Icons.aspect_ratio,
              _isArabic ? 'حجم الصورة' : 'Photo size',
              _photo.label,
            ),
            const SizedBox(height: 16),
            _settingRow(
              Icons.screen_rotation,
              _isArabic ? 'اتجاه الورق' : 'Orientation',
              _orientation == 'portrait'
                  ? (_isArabic ? 'عمودي' : 'Portrait')
                  : (_isArabic ? 'أفقي' : 'Landscape'),
            ),
            const SizedBox(height: 12),
            Text(
              _isArabic
                  ? 'تُجهّز الصفحة بأبعاد متناسبة مع المقاس المحدد. قد يحتاج المقاس الفيزيائي النهائي إلى إعدادات ورق مناسبة في الطابعة.'
                  : 'The page is generated to match the selected proportions. The final physical size may also depend on printer paper settings.',
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_isArabic ? 'إغلاق' : 'Close'),
          ),
        ],
      ),
    );
  }

  Widget _settingRow(IconData icon, String title, String value) {
    return Row(
      children: [
        Icon(icon, size: 22),
        const SizedBox(width: 12),
        Expanded(child: Text(title)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Future<void> _printNow() async {
    if (_isPrinting || !_layoutFits) return;

    setState(() => _isPrinting = true);

    try {
      final pngBytes = await _buildRasterSheet();

      await PrintQueueService.enqueue(
        fileBytes: pngBytes,
        fileName: 'Aljazeera_ID_Photos_$_selectedCount.png',
        mimeType: 'image/png',
        copies: 1,
      );

      if (!mounted) return;

      _showMessage(
        _isArabic
            ? 'تمت إضافة صور الهوية إلى قائمة انتظار الطباعة.'
            : 'ID photos added to the print queue.',
        success: true,
      );
    } catch (error) {
      if (mounted) {
        _showMessage(
          _isArabic
              ? 'تعذّرت إضافة صور الهوية إلى قائمة الطباعة.'
              : 'Could not add ID photos to the print queue.',
          success: false,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPrinting = false);
      }
    }
  }

  Future<Uint8List> _buildRasterSheet() async {
    final sourceBytes = await widget.imageFile.readAsBytes();
    final codec = await ui.instantiateImageCodec(sourceBytes);
    final frame = await codec.getNextFrame();
    final sourceImage = frame.image;

    final paper = _paper;
    final photo = _photo;

    // 300 DPI output raster gives approximately true physical page dimensions
    // when the print server/printer honors the image/PDF page size.
    const pixelsPerCm = 300 / 2.54;
    final printWidth = (paper.widthCm * pixelsPerCm).round();
    final printHeight = (paper.heightCm * pixelsPerCm).round();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, printWidth.toDouble(), printHeight.toDouble()),
      Paint()..color = const Color(0xFFFFFFFF),
    );

    final columns = _columns;
    final rows = (_selectedCount / columns).ceil();
    const gapCm = 0.2;
    final gapPx = gapCm * pixelsPerCm;
    final photoWidth = photo.widthCm * pixelsPerCm;
    final photoHeight = photo.heightCm * pixelsPerCm;
    final totalGridWidth = columns * photoWidth + (columns - 1) * gapPx;
    final totalGridHeight = rows * photoHeight + (rows - 1) * gapPx;

    if (totalGridWidth > printWidth || totalGridHeight > printHeight) {
      sourceImage.dispose();
      codec.dispose();
      recorder.endRecording().dispose();
      throw Exception(
        _isArabic
            ? 'الصور لا تتسع على الورقة بالمقاسات المختارة.'
            : 'Photos do not fit on the selected paper at these dimensions.',
      );
    }

    final startX = (printWidth - totalGridWidth) / 2;
    final startY = (printHeight - totalGridHeight) / 2;
    final paint = Paint()..filterQuality = FilterQuality.high;
    final sourceRect = Rect.fromLTWH(
      0,
      0,
      sourceImage.width.toDouble(),
      sourceImage.height.toDouble(),
    );

    for (var i = 0; i < _selectedCount; i++) {
      final row = i ~/ columns;
      final column = i % columns;
      final x = startX + column * (photoWidth + gapPx);
      final y = startY + row * (photoHeight + gapPx);
      canvas.drawImageRect(
        sourceImage,
        sourceRect,
        Rect.fromLTWH(x, y, photoWidth, photoHeight),
        paint,
      );
    }

    final picture = recorder.endRecording();
    final sheetImage = await picture.toImage(printWidth, printHeight);
    final byteData = await sheetImage.toByteData(
      format: ui.ImageByteFormat.png,
    );

    sourceImage.dispose();
    sheetImage.dispose();
    picture.dispose();
    codec.dispose();

    if (byteData == null) {
      throw Exception('Could not convert print sheet to PNG.');
    }

    return byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
  }

  void _showMessage(String message, {required bool success}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: success
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.error,
          duration: const Duration(seconds: 5),
        ),
      );
  }
}

class _PaperSize {
  final String label;
  final double widthCm;
  final double heightCm;

  const _PaperSize(this.label, this.widthCm, this.heightCm);
}

class _PhotoSize {
  final String label;
  final double widthCm;
  final double heightCm;

  const _PhotoSize(this.label, this.widthCm, this.heightCm);
}
