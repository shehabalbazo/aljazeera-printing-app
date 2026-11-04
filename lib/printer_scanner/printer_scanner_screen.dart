import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../l10n/app_localizations.dart';

class PrinterScannerScreen extends StatefulWidget {
  const PrinterScannerScreen({super.key});

  @override
  State<PrinterScannerScreen> createState() => _PrinterScannerScreenState();
}

class _PrinterScannerScreenState extends State<PrinterScannerScreen> {
  static const int _ippPort = 631;
  static const String _emulatorHost = '10.0.2.2';
  static const Duration _scanTimeout = Duration(milliseconds: 450);

  final TextEditingController _hostController = TextEditingController(
    text: _emulatorHost,
  );

  bool _isChecking = false;
  bool _isDisconnecting = false;
  bool _isScanning = false;
  bool _hasSavedServer = false;

  String? _statusMessage;
  bool _isSuccess = false;
  List<String> _discoveredHosts = [];

  @override
  void initState() {
    super.initState();
    _loadSavedServer();
  }

  @override
  void dispose() {
    _hostController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedServer() async {
    final prefs = await SharedPreferences.getInstance();
    final savedHost = prefs.getString('saved_ipp_host');
    final savedPort = prefs.getInt('saved_ipp_port');

    if (!mounted) return;

    final hasSavedServer = savedHost != null && savedHost.trim().isNotEmpty;
    setState(() {
      _hasSavedServer = hasSavedServer;
      _hostController.text = hasSavedServer ? savedHost!.trim() : _emulatorHost;
    });

    // Keep the configured IPP port at 631 only when a server is saved.
    if (hasSavedServer && savedPort != _ippPort) {
      await prefs.setInt('saved_ipp_port', _ippPort);
    }
  }

  bool _isValidHost(String host) {
    final address = InternetAddress.tryParse(host.trim());
    return address != null && address.type == InternetAddressType.IPv4;
  }

  void _showStatus(String message, {required bool success}) {
    if (!mounted) return;
    setState(() {
      _statusMessage = message;
      _isSuccess = success;
    });
  }

  Future<bool> _portIsOpen(String host, int port) async {
    Socket? socket;
    try {
      socket = await Socket.connect(host, port, timeout: _scanTimeout);
      return true;
    } catch (_) {
      return false;
    } finally {
      socket?.destroy();
    }
  }

  Future<void> _scanNetwork() async {
    if (_isScanning || _isChecking || _isDisconnecting) return;

    setState(() {
      _isScanning = true;
      _discoveredHosts = [];
      _statusMessage = null;
    });

    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
        includeLinkLocal: false,
      );

      final candidates = <String>{};

      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          final octets = address.address.split('.');
          if (octets.length != 4) continue;

          final first = int.tryParse(octets[0]) ?? -1;
          final second = int.tryParse(octets[1]) ?? -1;
          final isPrivate =
              first == 10 ||
              (first == 172 && second >= 16 && second <= 31) ||
              (first == 192 && second == 168);
          if (!isPrivate) continue;

          final prefix = '${octets[0]}.${octets[1]}.${octets[2]}';
          for (var host = 1; host <= 254; host++) {
            final candidate = '$prefix.$host';
            if (candidate != address.address) candidates.add(candidate);
          }
        }
      }

      if (candidates.isEmpty) {
        _showStatus(
          isArabic
              ? 'لم يتم العثور على واجهة شبكة محلية قابلة للفحص. في محاكي Android أدخل 10.0.2.2 يدويًا.'
              : 'No scannable local network was found. In the Android emulator, enter 10.0.2.2 manually.',
          success: false,
        );
        return;
      }

      final candidateList = candidates.toList();
      final found = <String>[];

      // Keep concurrency limited while scanning the local /24 subnet.
      const batchSize = 32;
      for (var i = 0; i < candidateList.length; i += batchSize) {
        if (!mounted) return;
        final batch = candidateList.skip(i).take(batchSize);
        final results = await Future.wait(
          batch.map(
            (host) async => await _portIsOpen(host, _ippPort) ? host : null,
          ),
        );
        for (final result in results) {
          if (result != null && !found.contains(result)) found.add(result);
        }
      }

      found.sort((a, b) {
        final aa = a.split('.').map(int.parse).toList();
        final bb = b.split('.').map(int.parse).toList();
        for (var i = 0; i < 4; i++) {
          final comparison = aa[i].compareTo(bb[i]);
          if (comparison != 0) return comparison;
        }
        return 0;
      });

      if (!mounted) return;
      setState(() => _discoveredHosts = found);

      if (found.isEmpty) {
        _showStatus(
          isArabic
              ? 'لم يُعثر على أجهزة تفتح المنفذ 631. تأكد من تشغيل خادم IPP واتصال الأجهزة بالشبكة نفسها.'
              : 'No devices with port 631 open were found. Make sure the IPP server is running and devices are on the same network.',
          success: false,
        );
      } else {
        _showStatus(
          isArabic
              ? 'تم العثور على ${found.length} جهازًا يفتح المنفذ 631. اختر عنوانًا ثم افحص الخادم.'
              : 'Found ${found.length} host(s) with port 631 open. Select an address and test the server.',
          success: true,
        );
      }
    } catch (error) {
      _showStatus(
        isArabic
            ? 'فشل البحث عن الشبكة: $error'
            : 'Network scan failed: $error',
        success: false,
      );
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _saveAndTestServer() async {
    if (_isChecking || _isDisconnecting || _isScanning) return;

    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final host = _hostController.text.trim();

    if (!_isValidHost(host)) {
      _showStatus(
        isArabic ? 'أدخل عنوان IPv4 صحيحًا.' : 'Enter a valid IPv4 address.',
        success: false,
      );
      return;
    }

    setState(() {
      _isChecking = true;
      _statusMessage = null;
    });

    Socket? socket;
    try {
      socket = await Socket.connect(
        host,
        _ippPort,
        timeout: const Duration(seconds: 4),
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('saved_ipp_host', host);
      await prefs.setInt('saved_ipp_port', _ippPort);

      if (mounted) setState(() => _hasSavedServer = true);

      _showStatus(
        isArabic
            ? 'يمكن الوصول إلى $host:$_ippPort. تم حفظ العنوان، لكن فتح المنفذ وحده لا يؤكد دعم IPP.'
            : '$host:$_ippPort is reachable. Address saved, but an open port alone does not confirm IPP support.',
        success: true,
      );
    } catch (error) {
      _showStatus(
        isArabic
            ? 'تعذر الوصول إلى الخادم: $error'
            : 'Could not reach the server: $error',
        success: false,
      );
    } finally {
      socket?.destroy();
      if (mounted) setState(() => _isChecking = false);
    }
  }

  Future<void> _disconnectServer() async {
    if (_isChecking || _isDisconnecting || !_hasSavedServer) return;

    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    setState(() {
      _isDisconnecting = true;
      _statusMessage = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('saved_ipp_host');
      await prefs.remove('saved_ipp_port');

      if (!mounted) return;
      setState(() {
        _hasSavedServer = false;
        _hostController.text = _emulatorHost;
      });
      _showStatus(
        isArabic ? 'تم حذف الخادم المحفوظ.' : 'Saved server removed.',
        success: true,
      );
    } catch (error) {
      _showStatus(
        isArabic
            ? 'تعذر حذف الإعدادات: $error'
            : 'Could not clear saved settings: $error',
        success: false,
      );
    } finally {
      if (mounted) setState(() => _isDisconnecting = false);
    }
  }

  Future<void> _selectDiscoveredHost(String host) async {
    if (_isChecking || _isDisconnecting || _isScanning) return;

    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    // Selecting a discovered host now also tests and saves it.
    setState(() {
      _isChecking = true;
      _hostController.text = host;
      _statusMessage = null;
    });

    Socket? socket;
    try {
      socket = await Socket.connect(
        host,
        _ippPort,
        timeout: const Duration(seconds: 4),
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('saved_ipp_host', host);
      await prefs.setInt('saved_ipp_port', _ippPort);

      if (!mounted) return;
      setState(() => _hasSavedServer = true);
      _showStatus(
        isArabic
            ? 'تم حفظ $host بنجاح. المنفذ 631 متاح، لكن يجب التأكد من أن الخدمة تدعم IPP.'
            : '$host was saved successfully. Port 631 is reachable, but confirm that the service supports IPP.',
        success: true,
      );
    } catch (error) {
      _showStatus(
        isArabic
            ? 'تعذر الاتصال بـ $host، لذلك لم يتم حفظه: $error'
            : 'Could not connect to $host, so it was not saved: $error',
        success: false,
      );
    } finally {
      socket?.destroy();
      if (mounted) setState(() => _isChecking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final isBusy = _isChecking || _isDisconnecting || _isScanning;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr.printerScannerTitle),
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.print_outlined, color: colors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isArabic ? 'خادم الطباعة (IPP)' : 'IPP Print Server',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isArabic
                        ? 'خادم الطباعة عبر HTTPS • المنفذ 631'
                        : 'Print server over HTTPS • Port 631',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _hostController,
                    enabled: !isBusy,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: isArabic
                          ? 'عنوان IP للكمبيوتر'
                          : 'Computer IP address',
                      hintText: _emulatorHost,
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.computer),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: isBusy ? null : _saveAndTestServer,
                    icon: _isChecking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.wifi),
                    label: Text(
                      _isChecking
                          ? (isArabic
                                ? 'جارٍ فحص الاتصال...'
                                : 'Testing connection...')
                          : (isArabic
                                ? 'حفظ وفحص الخادم'
                                : 'Save and test server'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: isBusy ? null : _scanNetwork,
                    icon: _isScanning
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.radar),
                    label: Text(
                      _isScanning
                          ? (isArabic
                                ? 'جارٍ البحث في الشبكة...'
                                : 'Scanning network...')
                          : (isArabic
                                ? 'البحث التلقائي عن الأجهزة'
                                : 'Auto-scan network'),
                    ),
                  ),
                  if (_hasSavedServer) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: isBusy ? null : _disconnectServer,
                      icon: const Icon(Icons.link_off),
                      label: Text(
                        isArabic ? 'حذف الخادم المحفوظ' : 'Remove saved server',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_discoveredHosts.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              isArabic
                  ? 'الأجهزة التي تفتح المنفذ 631'
                  : 'Hosts with port 631 open',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            ..._discoveredHosts.map(
              (host) => Card(
                child: ListTile(
                  leading: const Icon(Icons.devices),
                  title: Text(host),
                  subtitle: Text(
                    isArabic
                        ? 'لم يتم تأكيد دعم IPP بعد'
                        : 'IPP support not yet verified',
                  ),
                  trailing: IconButton(
                    tooltip: isArabic ? 'اختيار العنوان' : 'Use this address',
                    icon: const Icon(Icons.arrow_forward),
                    onPressed: isBusy
                        ? null
                        : () => _selectDiscoveredHost(host),
                  ),
                  onTap: isBusy ? null : () => _selectDiscoveredHost(host),
                ),
              ),
            ),
          ],
          if (_statusMessage != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _isSuccess
                    ? Colors.green.withValues(alpha: 0.10)
                    : colors.error.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _isSuccess ? Colors.green : colors.error,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _isSuccess ? Icons.check_circle : Icons.error,
                    color: _isSuccess ? Colors.green : colors.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_statusMessage!)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            isArabic
                ? 'في محاكي Android استخدم 10.0.2.2 للوصول إلى الكمبيوتر المضيف. على الهاتف الحقيقي، أدخل عنوان IPv4 للكمبيوتر على شبكة Wi-Fi نفسها.'
                : 'In the Android emulator, use 10.0.2.2 to reach the host computer. On a real phone, enter the computer IPv4 address on the same Wi-Fi network.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
