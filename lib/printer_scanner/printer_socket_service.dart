import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// خدمة مسؤولة عن الاتصال بأجهزة الشبكة عبر TCP.
///
/// ملاحظة مهمة:
/// نجاح الاتصال بالمنفذ 9100 لا يؤكد أن الجهاز طابعة.
/// ونجاح إرسال البيانات لا يؤكد أن الورقة طُبعت فعلياً.
class PrinterSocketService {
  // المنفذ الافتراضي المستخدم غالباً للطباعة الخام RAW.
  static const int defaultPort = 9100;

  /// اختبار إمكانية الاتصال بعنوان IP ومنفذ محدد.
  ///
  /// ترجع true إذا تم فتح اتصال TCP بنجاح،
  /// وfalse إذا فشل الاتصال أو انتهت المهلة.
  static Future<bool> testConnection(
    String ip, {
    int port = defaultPort,
    int timeoutMs = 300,
  }) async {
    // التحقق من صحة المدخلات قبل محاولة الاتصال.
    final address = InternetAddress.tryParse(ip.trim());

    if (address == null || port < 1 || port > 65535 || timeoutMs <= 0) {
      return false;
    }

    Socket? socket;

    try {
      // نحاول الاتصال، مع تحديد مهلة حتى لا ينتظر التطبيق طويلاً.
      socket = await Socket.connect(
        address,
        port,
        timeout: Duration(milliseconds: timeoutMs),
      );

      // نجاح فتح الاتصال لا يعني أن الجهاز طابعة مؤكدة.
      return true;
    } catch (_) {
      // عند فشل الاتصال، نرجع false بدلاً من تعطيل التطبيق.
      return false;
    } finally {
      // إغلاق الاتصال في جميع الحالات، حتى عند حدوث خطأ.
      socket?.destroy();
    }
  }

  /// البحث عن أجهزة تستجيب على المنفذ المحدد داخل شبكة فرعية.
  ///
  /// مثال:
  /// subnetBase: '192.168.1'
  /// يفحص العناوين من 192.168.1.1 إلى 192.168.1.254.
  ///
  /// هذه الدالة لا تكتشف نطاق الشبكة تلقائياً؛
  /// يجب تمرير النطاق الصحيح من الشاشة.
  static Stream<String> discoverPrintersInSubnet({
    String subnetBase = '192.168.1',
    int port = defaultPort,
    int timeoutMs = 350,
    int batchSize = 20,
  }) async* {
    // التأكد من أن الجزء الأساسي يمثل عنوان IPv4 صالحاً.
    final sampleAddress = InternetAddress.tryParse('$subnetBase.1');

    if (sampleAddress == null ||
        sampleAddress.type != InternetAddressType.IPv4) {
      throw ArgumentError('subnetBase يجب أن يكون نطاق IPv4 مثل 192.168.1');
    }

    if (port < 1 || port > 65535 || timeoutMs <= 0 || batchSize <= 0) {
      throw ArgumentError('إعدادات البحث غير صالحة.');
    }

    // نفحص مجموعة من العناوين بالتوازي لتقليل وقت الانتظار،
    // من دون إرسال جميع الطلبات الـ 254 في اللحظة نفسها.
    final List<Future<String?>> futures = [];

    for (int i = 1; i <= 254; i++) {
      final ip = '$subnetBase.$i';

      futures.add(
        testConnection(ip, port: port, timeoutMs: timeoutMs).then((isOpen) {
          // نعيد عنوان الجهاز إذا استجاب على المنفذ فقط.
          // لا يعني ذلك أنه طابعة مؤكدة.
          return isOpen ? ip : null;
        }),
      );

      // عند اكتمال المجموعة، ننتظر نتائجها ثم نمرر العناوين.
      if (futures.length >= batchSize || i == 254) {
        final results = await Future.wait(futures);

        for (final foundIp in results) {
          if (foundIp != null) {
            yield foundIp;
          }
        }

        // تفريغ المجموعة قبل متابعة العناوين التالية.
        futures.clear();
      }
    }
  }

  /// إرسال بيانات خام عبر TCP إلى الجهاز المحدد.
  ///
  /// true تعني أن عملية الإرسال والإغلاق اكتملت دون خطأ معروف.
  /// لا تعني أن الطابعة أكملت الطباعة أو أخرجت الورقة.
  static Future<bool> sendRawData(
    String ip,
    List<int> bytes, {
    int port = defaultPort,
    int connectTimeoutMs = 5000,
    int sendTimeoutMs = 5000,
  }) async {
    final address = InternetAddress.tryParse(ip.trim());

    // لا نحاول الاتصال إذا كانت المدخلات غير صالحة.
    if (address == null ||
        port < 1 ||
        port > 65535 ||
        connectTimeoutMs <= 0 ||
        sendTimeoutMs <= 0 ||
        bytes.isEmpty) {
      return false;
    }

    Socket? socket;

    try {
      // فتح اتصال مع الجهاز ضمن مهلة محددة.
      socket = await Socket.connect(
        address,
        port,
        timeout: Duration(milliseconds: connectTimeoutMs),
      );

      // تحويل البيانات إلى Uint8List قبل إرسالها.
      socket.add(Uint8List.fromList(bytes));

      // انتظار دفع البيانات إلى الاتصال، مع تحديد مهلة.
      await socket.flush().timeout(Duration(milliseconds: sendTimeoutMs));

      // إغلاق الاتصال بعد إرسال البيانات.
      await socket.close().timeout(const Duration(seconds: 2));

      return true;
    } catch (_) {
      // فشل الاتصال أو الإرسال أو الإغلاق.
      return false;
    } finally {
      // ضمان تحرير موارد الاتصال حتى لو حدث استثناء.
      socket?.destroy();
    }
  }
}
