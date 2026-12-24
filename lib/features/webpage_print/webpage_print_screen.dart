import 'dart:typed_data';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter_native_html_to_pdf/flutter_native_html_to_pdf.dart';
import '../print_queue/print_queue_service.dart';

class WebpagePrintScreen extends StatefulWidget {
  const WebpagePrintScreen({super.key});

  @override
  State<WebpagePrintScreen> createState() => _WebpagePrintScreenState();
}

class _WebpagePrintScreenState extends State<WebpagePrintScreen> {
  final TextEditingController _urlController = TextEditingController();

  final HtmlToPdfConverter _converter = HtmlToPdfConverter();

  WebViewController? _webController;

  Uint8List? _pdfBytes;
  String? _loadedUrl;

  bool _isLoading = false;
  bool _isConverting = false;
  bool _isPrinting = false;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  // ==========================================
  // تحميل صفحة الويب
  // ==========================================

  Future<void> _loadWebsite() async {
    String input = _urlController.text.trim();

    if (input.isEmpty) {
      _showMessage(
        _isArabic ? 'أدخل رابط الموقع أولاً' : 'Enter a website URL',
      );
      return;
    }

    if (!input.startsWith('https://') && !input.startsWith('http://')) {
      input = 'https://$input';
    }

    final uri = Uri.tryParse(input);

    if (uri == null ||
        !uri.hasAuthority ||
        !['http', 'https'].contains(uri.scheme)) {
      _showMessage(_isArabic ? 'رابط الموقع غير صالح' : 'Invalid website URL');
      return;
    }

    setState(() {
      _isLoading = true;
      _pdfBytes = null;
      _loadedUrl = uri.toString();
      _webController = null;
    });

    final controller = WebViewController();

    try {
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);

      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) {
              setState(() => _isLoading = false);
            }
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true && mounted) {
              setState(() => _isLoading = false);

              _showMessage(
                _isArabic ? 'تعذر تحميل صفحة الموقع' : 'Failed to load webpage',
              );
            }
          },
        ),
      );

      await controller.loadRequest(uri);

      if (!mounted) return;

      setState(() {
        _webController = controller;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      _showMessage(
        _isArabic ? 'حدث خطأ أثناء فتح الموقع' : 'Error opening website',
      );
    }
  }

  // ==========================================
  // إضافة CSS لتحسين الطباعة
  // ==========================================

  String _prepareHtmlForPrinting(String originalHtml) {
    final baseTag = '<base href="$_loadedUrl">';

    String html = originalHtml;

    final headRegex = RegExp(r'<head[^>]*>', caseSensitive: false);

    const printCss = '''
      <style>
        @page {
          size: A4;
          margin: 12mm;
        }

        @media print {

          html,
          body {
            width: auto !important;
            height: auto !important;
            min-height: 0 !important;
            max-height: none !important;
            overflow: visible !important;
            position: static !important;
          }

          body {
            margin: 0 !important;
            -webkit-print-color-adjust: exact !important;
            print-color-adjust: exact !important;
          }

          * {
            max-height: none !important;
          }

          img {
            max-width: 100% !important;
            height: auto;
            break-inside: avoid;
            page-break-inside: avoid;
          }

          table {
            max-width: 100% !important;
          }

          pre {
            white-space: pre-wrap !important;
            overflow-wrap: break-word !important;
          }

          iframe,
          video {
            max-width: 100% !important;
          }
        }
      </style>
    ''';

    final headMatch = headRegex.firstMatch(html);

    if (headMatch != null) {
      html = html.replaceRange(
        headMatch.end,
        headMatch.end,
        '$baseTag$printCss',
      );
    } else {
      html =
          '''
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="UTF-8">
      $baseTag
      $printCss
    </head>
    <body>
      $html
    </body>
    </html>
  ''';
    }

    return html;
  }

  // ==========================================
  // تحويل صفحة الويب إلى PDF
  // ==========================================

  Future<void> _convertToPdf() async {
    if (_webController == null || _loadedUrl == null) {
      return;
    }

    if (_isLoading || _isConverting) return;

    setState(() {
      _isConverting = true;
      _pdfBytes = null;
    });

    try {
      // استخراج HTML من صفحة WebView الحالية.
      final htmlResult = await _webController!.runJavaScriptReturningResult(
        'document.documentElement.outerHTML',
      );

      String originalHtml;

      if (htmlResult is String) {
        try {
          final decoded = jsonDecode(htmlResult);
          originalHtml = decoded is String ? decoded : htmlResult;
        } on FormatException {
          originalHtml = htmlResult;
        }
      } else {
        originalHtml = htmlResult.toString();
      }

      if (originalHtml.isEmpty) {
        throw Exception('Could not extract webpage HTML');
      }

      // تجهيز HTML للطباعة.
      final html = _prepareHtmlForPrinting(originalHtml);

      // تحويل HTML إلى PDF بحجم A4.
      final pdfBytes = await _converter.convertHtmlToPdfBytes(
        html: html,
        pageSize: PdfPageSize.a4,
      );

      // التأكد من أن الملف PDF صالح.
      if (pdfBytes.length < 5 ||
          String.fromCharCodes(pdfBytes.take(5)) != '%PDF-') {
        throw Exception('Invalid PDF generated');
      }

      if (!mounted) return;

      setState(() {
        _pdfBytes = pdfBytes;
      });

      _showMessage(
        _isArabic ? 'تم إنشاء ملف PDF بنجاح' : 'PDF created successfully',
      );
    } catch (e) {
      if (mounted) {
        _showMessage(
          _isArabic
              ? 'فشل تحويل الصفحة إلى PDF: $e'
              : 'PDF conversion failed: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isConverting = false);
      }
    }
  }

  // ==========================================
  // إرسال PDF إلى خادم الطباعة
  // ==========================================

  Future<void> _printPdf() async {
    if (_pdfBytes == null || _isPrinting) return;

    setState(() => _isPrinting = true);

    try {
      await PrintQueueService.enqueue(
        fileBytes: _pdfBytes!,
        fileName: 'Webpage_Print.pdf',
        mimeType: 'application/pdf',
        copies: 1,
      );

      if (!mounted) return;

      _showMessage(
        _isArabic
            ? 'تمت إضافة صفحة الويب إلى قائمة انتظار الطباعة.'
            : 'Webpage added to the print queue.',
      );
    } catch (error) {
      if (mounted) {
        _showMessage(
          _isArabic
              ? 'تعذّرت إضافة صفحة الويب إلى قائمة الطباعة.'
              : 'Could not add webpage to the print queue.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPrinting = false);
      }
    }
  }

  // ==========================================
  // عرض الرسائل
  // ==========================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ==========================================
  // التخلص من الموارد
  // ==========================================

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  // ==========================================
  // واجهة المستخدم
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isArabic ? 'طباعة صفحات الويب' : 'Webpage Printing'),
      ),

      body: SafeArea(
        child: Column(
          children: [
            // حقل إدخال الرابط
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _urlController,
                    keyboardType: TextInputType.url,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: _isArabic ? 'رابط الموقع' : 'Website URL',
                      hintText: 'https://example.com',
                      prefixIcon: const Icon(Icons.language),
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _loadWebsite(),
                  ),

                  const SizedBox(height: 12),

                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isLoading ? null : _loadWebsite,
                      icon: const Icon(Icons.open_in_browser),
                      label: Text(_isArabic ? 'فتح الموقع' : 'Open Website'),
                    ),
                  ),
                ],
              ),
            ),

            // معاينة صفحة الويب
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: colors.outlineVariant),
                  borderRadius: BorderRadius.circular(12),
                ),
                clipBehavior: Clip.antiAlias,
                child: _webController == null
                    ? Center(
                        child: Text(
                          _isArabic
                              ? 'أدخل رابط الموقع لعرضه هنا'
                              : 'Enter a URL to preview the website',
                        ),
                      )
                    : WebViewWidget(controller: _webController!),
              ),
            ),

            // مؤشر العمليات
            if (_isLoading || _isConverting || _isPrinting)
              const LinearProgressIndicator(),

            // أزرار التحويل والطباعة
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed:
                          _webController == null || _isLoading || _isConverting
                          ? null
                          : _convertToPdf,
                      icon: const Icon(Icons.picture_as_pdf),
                      label: Text(
                        _isConverting
                            ? (_isArabic ? 'جارٍ التحويل...' : 'Converting...')
                            : (_isArabic ? 'تحويل إلى PDF' : 'Convert to PDF'),
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _pdfBytes == null || _isPrinting
                          ? null
                          : _printPdf,
                      icon: const Icon(Icons.print),
                      label: Text(
                        _isPrinting
                            ? (_isArabic ? 'جارٍ الإرسال...' : 'Sending...')
                            : (_isArabic ? 'طباعة الصفحة' : 'Print Webpage'),
                      ),
                    ),
                  ),

                  if (_pdfBytes != null) ...[
                    const SizedBox(height: 8),

                    Text(
                      _isArabic
                          ? 'ملف PDF جاهز للطباعة'
                          : 'PDF ready for printing',
                      style: TextStyle(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
