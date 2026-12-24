
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';

import '../../l10n/app_localizations.dart';
import 'id_photo_grid_preview_screen.dart';

class IdPhotoPickerScreen extends StatefulWidget {
  const IdPhotoPickerScreen({super.key});

  @override
  State<IdPhotoPickerScreen> createState() => _IdPhotoPickerScreenState();
}

class _IdPhotoPickerScreenState extends State<IdPhotoPickerScreen> {
  // الصورة المختارة بعد الانتهاء من القص.
  File? _selectedImage;

  // أداة اختيار الصور من الكاميرا أو المعرض.
  final ImagePicker _picker = ImagePicker();

  // منع تنفيذ أكثر من عملية اختيار أو قص في الوقت نفسه.
  bool _isProcessing = false;

  // مقاس الصورة الذي سيُستخدم في القص والمعاينة والطباعة.
  String _selectedPhotoSize = '3.5x4.5';

  static const Map<String, ({String label, double width, double height})>
      _photoSizes = {
    '3.5x4.5': (label: '3.5 × 4.5 cm', width: 3.5, height: 4.5),
    '3x4': (label: '3 × 4 cm', width: 3, height: 4),
    '4x6': (label: '4 × 6 cm', width: 4, height: 6),
    '5x5': (label: '5 × 5 cm', width: 5, height: 5),
    '10x15': (label: '10 × 15 cm', width: 10, height: 15),
  };

  // معرفة اللغة الحالية لعرض رسائل الأخطاء المناسبة.
  bool get _isArabic =>
      Localizations.localeOf(context).languageCode == 'ar';

  // عرض رسالة باستخدام ألوان الثيم العام.
  void _showMessage(String message, {bool isError = true}) {
    if (!mounted) return;

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor:
              isError ? colorScheme.error : colorScheme.inverseSurface,
          duration: const Duration(seconds: 3),
        ),
      );
  }

  // اختيار صورة من الكاميرا أو المعرض.
  Future<void> _pickImage(ImageSource source) async {
    if (_isProcessing) return;

    setState(() => _isProcessing = true);

    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 100,
      );

      // إذا ألغى المستخدم الاختيار، لا نغيّر الصورة الحالية.
      if (pickedFile == null) return;

      // Choose the required print size after selecting the source image.
      final selectedSize = await _choosePhotoSize();
      if (selectedSize == null || !mounted) return;

      setState(() {
        _selectedPhotoSize = selectedSize;
        _selectedImage = null;
      });
      await _cropImage(pickedFile.path);
    } catch (error) {
      debugPrint('Error selecting photo: $error');

      _showMessage(
        _isArabic
            ? 'تعذّر فتح الصورة. حاول مرة أخرى.'
            : 'Could not open the image. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  // اختيار مقاس الصورة بعد اختيارها من المعرض أو الكاميرا.
  Future<String?> _choosePhotoSize() async {
    final isArabic = _isArabic;
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(isArabic ? 'اختر مقاس الصورة' : 'Choose photo size'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: _photoSizes.entries.map((entry) {
            final label = isArabic
                ? '${entry.value.width} × ${entry.value.height} سم'
                : entry.value.label;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.crop),
              title: Text(label),
              onTap: () => Navigator.of(dialogContext).pop(entry.key),
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(null),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
        ],
      ),
    );
  }

  // قص الصورة بنسبة أبعاد الصورة الشخصية المطلوبة.
  Future<void> _cropImage(String filePath) async {
    final tr = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final photoSize = _photoSizes[_selectedPhotoSize]!;
    final croppedFile = await ImageCropper().cropImage(
      sourcePath: filePath,
      aspectRatio: CropAspectRatio(
        ratioX: photoSize.width,
        ratioY: photoSize.height,
      ),
      compressFormat: ImageCompressFormat.jpg,
      compressQuality: 100,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: '${tr.selectPhoto} (${photoSize.label})',
          toolbarColor: colorScheme.surface,
          toolbarWidgetColor: colorScheme.onSurface,
          initAspectRatio: CropAspectRatioPreset.ratio4x3,
          lockAspectRatio: true,
        ),
        IOSUiSettings(
          title: '${tr.selectPhoto} (${photoSize.label})',
          aspectRatioLockEnabled: true,
        ),
      ],
    );

    // الاحتفاظ بالصورة السابقة إذا ألغى المستخدم عملية القص.
    if (croppedFile == null || !mounted) return;

    setState(() {
      _selectedImage = File(croppedFile.path);
    });

    _showMessage(
      _isArabic
          ? 'تم تجهيز الصورة بنجاح.'
          : 'Photo prepared successfully.',
      isError: false,
    );
  }

  // الانتقال إلى شاشة معاينة الصور على ورقة A4.
  void _proceedToGridPreview() {
    if (_selectedImage == null || _isProcessing) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => IdPhotoGridPreviewScreen(
          imageFile: _selectedImage!,
          initialPhotoSize: _selectedPhotoSize,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      // يأخذ AppBar تنسيقه من الثيم العام للتطبيق.
      appBar: AppBar(
        title: Text(tr.selectPhoto),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // منطقة معاينة الصورة أو الحالة الأولية.
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: colorScheme.outlineVariant,
                    ),
                  ),
                  child: _isProcessing
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CircularProgressIndicator(),
                              const SizedBox(height: 16),
                              Text(
                                _isArabic
                                    ? 'جارٍ تجهيز الصورة...'
                                    : 'Preparing photo...',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        )
                      : _selectedImage != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.file(
                                _selectedImage!,
                                width: double.infinity,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) {
                                  return Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.broken_image_outlined,
                                          size: 56,
                                          color: colorScheme.error,
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          _isArabic
                                              ? 'تعذّر عرض الصورة.'
                                              : 'Could not display the image.',
                                          textAlign: TextAlign.center,
                                          style: theme.textTheme.bodyMedium,
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            )
                          : Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add_a_photo_outlined,
                                    size: 72,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    tr.noPhotoSelected,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _isArabic
                                        ? 'اختر صورة من الكاميرا أو المعرض.'
                                        : 'Choose a photo from the camera or gallery.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                ),
              ),

              const SizedBox(height: 16),

              const SizedBox(height: 12),

              // أزرار اختيار الصورة، مع اعتماد تنسيقها على الثيم العام.
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isProcessing
                          ? null
                          : () => _pickImage(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(tr.camera),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isProcessing
                          ? null
                          : () => _pickImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(tr.gallery),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                    ),
                  ),
                ],
              ),

              // إظهار زر المتابعة فقط عند توفر صورة مقصوصة.
              if (_selectedImage != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed:
                        _isProcessing ? null : _proceedToGridPreview,
                    icon: const Icon(Icons.grid_on),
                    label: Text(tr.proceedToGridPreview),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
