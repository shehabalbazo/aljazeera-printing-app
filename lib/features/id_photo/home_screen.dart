import 'package:flutter/material.dart';
// مكتبة Flutter الأساسية لبناء الواجهات والعناصر مثل Card وAppBar.

import 'package:shared_preferences/shared_preferences.dart';
// مكتبة لحفظ وقراءة بيانات بسيطة محليًا، مثل عنوان IP الخاص بالطابعة.

import '../../main.dart';
// نستورد ملف التطبيق الرئيسي لاستخدام دالة تبديل اللغة setLocale.

import '../../l10n/app_localizations.dart';
// نستورد ملفات الترجمة لاستخدام النصوص العربية والإنجليزية.

import '../../printer_scanner/printer_scanner_screen.dart';
// نستورد شاشة البحث عن الطابعات والاتصال بها.

import 'id_photo_picker_screen.dart';
import 'general_print_screen.dart';
// نستورد شاشة اختيار صورة الهوية من الكاميرا أو المعرض.

import '../document_scanner/document_scanner_screen.dart';
import '../../features/webpage_print/webpage_print_screen.dart';
import '../print_queue/print_history_screen.dart';

// StatefulWidget: نستخدمه لأن بيانات الشاشة تتغير، مثل عنوان الطابعة المحفوظ.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

// يحتوي هذا الكلاس على حالة الشاشة والمنطق الخاص بها.
class _HomeScreenState extends State<HomeScreen> {
  // علامة ? تسمح بأن تكون القيمة null إذا لم تكن بيانات الطابعة محفوظة.
  String? _savedIp;

  // منفذ خادم IPP.
  int? _savedPort;

  // نستخدم هذا المتغير لمعرفة هل انتهينا من تحميل بيانات الطابعة.
  bool _isLoadingPrinter = true;

  @override
  void initState() {
    super.initState();

    // تعمل هذه الدالة مرة عند إنشاء حالة الشاشة.
    // نقرأ بيانات الطابعة المحفوظة عند فتح الصفحة.
    _loadSavedPrinter();
  }

  // تحميل بيانات الطابعة من الذاكرة المحلية.
  // Future و async لأن قراءة البيانات عملية غير متزامنة.
  Future<void> _loadSavedPrinter() async {
    final prefs = await SharedPreferences.getInstance();

    // mounted تتحقق من أن الشاشة ما زالت موجودة قبل تحديثها.
    if (!mounted) return;

    // setState تخبر Flutter بأن البيانات تغيرت،
    // وبالتالي يجب إعادة بناء الواجهة بالقيم الجديدة.
    setState(() {
      _savedIp = prefs.getString('saved_ipp_host');

      // إذا لم يكن المنفذ محفوظًا، نستخدم منفذ IPP الافتراضي 631.
      _savedPort = prefs.getInt('saved_ipp_port') ?? 631;

      // انتهى تحميل بيانات الطابعة.
      _isLoadingPrinter = false;
    });
  }

  // فتح شاشة الطابعة، ثم إعادة قراءة البيانات عند الرجوع.
  Future<void> _openPrinterScanner() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        // نحدد الشاشة التي نريد فتحها.
        builder: (_) => const PrinterScannerScreen(),
      ),
    );

    // بعد الرجوع من شاشة الطابعة، نتأكد أن الشاشة الرئيسية ما زالت موجودة.
    if (mounted) {
      // نقرأ البيانات مجددًا حتى تظهر أي تغييرات أجراها المستخدم.
      await _loadSavedPrinter();
    }
  }

  // الانتقال إلى شاشة اختيار صورة الهوية.
  void _openIdPhotoPicker() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const IdPhotoPickerScreen()),
    );
  }

  // فتح قسم طباعة الملفات والصور.
  void _openGeneralPrint() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const GeneralPrintScreen()),
    );
  }

  void _openDocumentScanner() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const DocumentScannerScreen()),
    );
  }

  // فتح شاشة طباعة صفحات الويب.
  void _openWebpagePrint() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const WebpagePrintScreen()),
    );
  }

  void _openPrintHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PrintHistoryScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    // tr يتيح الوصول إلى النصوص المترجمة.
    final tr = AppLocalizations.of(context)!;

    // نقرأ الثيم الحالي وألوانه بدل تكرار الألوان الثابتة.
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    // نحدد اللغة الحالية لاختيار النصوص الإضافية المناسبة.
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    // وجود IP يعني أن بيانات الطابعة محفوظة فقط،
    // ولا يعني بالضرورة أن الطابعة متصلة حاليًا.
    final hasSavedPrinter = _savedIp != null && _savedIp!.trim().isNotEmpty;

    return Scaffold(
      // لون خلفية الشاشة مأخوذ من ثيم التطبيق.
      backgroundColor: colors.surface,

      // AppBar هو الشريط العلوي الذي يحتوي عنوان التطبيق وزر اللغة.
      appBar: AppBar(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,

        // نضع اسم التطبيق وتحته وصفًا مختصرًا.
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr.appTitle,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),

            // وصف توضيحي صغير تحت اسم التطبيق.
            Text(
              'Printer Management',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),

        // actions تحتوي الأزرار الموجودة في الطرف الآخر من AppBar.
        actions: [
          IconButton(
            tooltip: isArabic ? 'English' : 'العربية',
            icon: const Icon(Icons.language),

            // عند الضغط ننتقل إلى اللغة الأخرى.
            onPressed: () {
              final nextLocale = isArabic
                  ? const Locale('en')
                  : const Locale('ar');

              // نطلب من التطبيق الرئيسي تغيير اللغة.
              AljazeeraPrintApp.setLocale(context, nextLocale);
            },
          ),

          const SizedBox(width: 8),
        ],
      ),

      // SafeArea تحمي المحتوى من التداخل مع حواف الجهاز.
      // ListView تسمح بالتمرير إذا كانت الشاشة صغيرة.
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),

          children: [
            // عنوان لوحة الإدارة.
            Text(
              isArabic ? 'إدارة الطابعات' : 'Printer dashboard',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 6),

            // وصف مختصر لوظائف التطبيق.
            Text(
              isArabic
                  ? 'إدارة الاتصال وتجهيز الصور للطباعة من مكان واحد.'
                  : 'Manage printer connections and prepare photos in one place.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),

            const SizedBox(height: 24),

            // ==============================
            // بطاقة الطابعة المحفوظة
            // ==============================
            Card(
              margin: EdgeInsets.zero,
              elevation: 0,

              // لون البطاقة مأخوذ من الثيم.
              color: colors.surfaceContainerLow,

              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: colors.outlineVariant),
              ),

              child: Padding(
                padding: const EdgeInsets.all(18),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // أيقونة الطابعة داخل مربع بلون هادئ.
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: colors.primaryContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.print_rounded,
                            color: colors.onPrimaryContainer,
                            size: 26,
                          ),
                        ),

                        const SizedBox(width: 12),

                        // Expanded يسمح للنص باستخدام المساحة المتاحة.
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isArabic ? 'الطابعة المحفوظة' : 'Saved printer',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const SizedBox(height: 4),

                              // نعرض حالة تحميل البيانات أو وجودها.
                              Text(
                                _isLoadingPrinter
                                    ? (isArabic
                                          ? 'جارٍ تحميل البيانات...'
                                          : 'Loading printer details...')
                                    : hasSavedPrinter
                                    ? (isArabic
                                          ? 'بيانات الطابعة محفوظة'
                                          : 'Printer details saved')
                                    : tr.noPrinterConnected,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // لا نعرض تفاصيل الطابعة قبل انتهاء التحميل.
                    if (!_isLoadingPrinter && hasSavedPrinter) ...[
                      _PrinterInfoRow(
                        label: isArabic
                            ? 'عنوان خادم IPP'
                            : 'IPP server address',
                        value: _savedIp!,
                      ),

                      const SizedBox(height: 10),

                      _PrinterInfoRow(
                        label: isArabic ? 'المنفذ' : 'Port',
                        value: '${_savedPort ?? 631}',
                      ),

                      const SizedBox(height: 8),

                      // توضيح مهم: البيانات المحفوظة لا تثبت الاتصال الحالي.
                      Text(
                        isArabic
                            ? 'حفظ البيانات لا يعني أن الاتصال بالطابعة نشط حاليًا.'
                            : 'Saved details do not confirm an active connection.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),

                      const SizedBox(height: 16),
                    ],

                    // زر فتح شاشة البحث عن الطابعات.
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _openPrinterScanner,
                        icon: const Icon(Icons.wifi_find_rounded),
                        label: Text(
                          isArabic
                              ? 'البحث عن طابعة أو الاتصال بها'
                              : 'Find or connect a printer',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 28),

            // عنوان قسم الوظائف.
            Text(
              isArabic ? 'الوظائف الرئيسية' : 'Main features',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            // ==============================
            // بطاقة صور الهوية
            // ==============================
            _FeatureCard(
              icon: Icons.badge_outlined,
              title: tr.idPhotoTitle,
              subtitle: tr.idPhotoSubtitle,
              color: colors.primary,

              // هذه البطاقة فعالة وتفتح شاشة اختيار الصورة.
              onTap: _openIdPhotoPicker,
            ),

            const SizedBox(height: 12),

            // ==============================
            // بطاقة الطباعة العامة
            // ==============================
            _FeatureCard(
              icon: Icons.description_outlined,
              title: tr.generalPrintTitle,
              subtitle: tr.generalPrintSubtitle,
              color: colors.tertiary,

              // فتح صفحة اختيار الملفات والصور للطباعة.
              onTap: _openGeneralPrint,
            ),

            const SizedBox(height: 12),

            // ==============================
            // بطاقة المسح الضوئي للمستندات
            // ==============================
            _FeatureCard(
              icon: Icons.document_scanner_outlined,
              title: isArabic ? 'مسح المستندات' : 'Document Scanner',
              subtitle: isArabic
                  ? 'مسح الأوراق وتحويلها إلى PDF'
                  : 'Scan documents and convert them to PDF',
              color: colors.secondary,
              onTap: _openDocumentScanner,
            ),

            const SizedBox(height: 12),

            // ==============================
            // بطاقة طباعة صفحات الويب
            // ==============================
            _FeatureCard(
              icon: Icons.language_rounded,
              title: isArabic ? 'طباعة صفحات الويب' : 'Webpage Printing',
              subtitle: isArabic
                  ? 'فتح صفحات الإنترنت وتحويلها إلى PDF وطباعتها.'
                  : 'Open web pages, convert them to PDF and print.',
              color: colors.secondary,
              onTap: _openWebpagePrint,
            ),

            const SizedBox(height: 12),

            // ==============================
            // بطاقة سجل الطباعة
            // ==============================
            _FeatureCard(
              icon: Icons.history_rounded,
              title: isArabic ? 'سجل الطباعة' : 'Print History',
              subtitle: isArabic
                  ? 'عرض مهام الطباعة السابقة وحالتها.'
                  : 'View previous print jobs and their status.',
              color: colors.primary,
              onTap: _openPrintHistory,
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// ويدجت صغيرة لعرض معلومة واحدة عن الطابعة
// ==========================================
class _PrinterInfoRow extends StatelessWidget {
  const _PrinterInfoRow({required this.label, required this.value});

  // اسم المعلومة، مثل IP Address أو Port.
  final String label;

  // القيمة التي نريد عرضها.
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Row(
      children: [
        // يأخذ العنوان المساحة المتاحة.
        Expanded(
          child: Text(label, style: TextStyle(color: colors.onSurfaceVariant)),
        ),

        const SizedBox(width: 12),

        // Flexible يساعد على منع تجاوز النص الطويل حدود الشاشة.
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

// ==========================================
// ويدجت قابلة لإعادة الاستخدام لبطاقات الوظائف
// ==========================================
class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.footer,
  });

  // أيقونة الوظيفة.
  final IconData icon;

  // عنوان البطاقة.
  final String title;

  // وصف مختصر للوظيفة.
  final String subtitle;

  // اللون المستخدم في الأيقونة.
  final Color color;

  // الدالة التي تنفذ عند الضغط، أو null إذا كانت البطاقة غير فعالة.
  final VoidCallback? onTap;

  // نص إضافي اختياري، مثل "قيد التطوير".
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: colors.surfaceContainerLow,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),

      // InkWell يضيف تأثير الضغط على البطاقة.
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Row(
            children: [
              // خلفية الأيقونة بلون شفاف.
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: color, size: 28),
              ),

              const SizedBox(width: 14),

              // العنوان والوصف والنص الإضافي.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),

                    // لا يظهر هذا الجزء إلا إذا مررنا footer.
                    if (footer != null) ...[
                      const SizedBox(height: 8),

                      Text(
                        footer!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.tertiary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // سهم يشير إلى إمكانية فتح الوظيفة.
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
