import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:better_share_handler/better_share_handler.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'features/id_photo/home_screen.dart';
import 'l10n/app_localizations.dart';
import 'features/shared_files/shared_file_preview_screen.dart';

void main() {
  runApp(const AljazeeraPrintApp());
}

class AljazeeraPrintApp extends StatefulWidget {
  const AljazeeraPrintApp({super.key});

  static void setLocale(BuildContext context, Locale newLocale) {
    final state = context.findAncestorStateOfType<_AljazeeraPrintAppState>();
    state?.setLocale(newLocale);
  }

  @override
  State<AljazeeraPrintApp> createState() => _AljazeeraPrintAppState();
}

class _AljazeeraPrintAppState extends State<AljazeeraPrintApp> {
  Locale _locale = const Locale('en');

  StreamSubscription<SharedMedia>? _shareSubscription;

  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  void setLocale(Locale locale) {
    setState(() {
      _locale = locale;
    });
  }

  @override
  void initState() {
    super.initState();
    _initializeShareHandler();
  }

  Future<void> _initializeShareHandler() async {
    final handler = ShareHandler.instance;

    _shareSubscription = handler.sharedMediaStream.listen(_handleSharedMedia);

    final initialMedia = await handler.getInitialSharedMedia();

    if (initialMedia != null) {
      await _handleSharedMedia(initialMedia);
      await handler.resetInitialSharedMedia();
    }
  }

  Future<void> _handleSharedMedia(SharedMedia media) async {
    final attachments = media.attachments ?? [];

    for (final attachment in attachments) {
      final path = attachment?.path;

      if (path == null || path.isEmpty) continue;

      final file = File(path);

      if (!await file.exists()) continue;

      final extension = path.split('.').last.toLowerCase();

      String mimeType;

      switch (extension) {
        case 'pdf':
          mimeType = 'application/pdf';
          break;
        case 'jpg':
        case 'jpeg':
          mimeType = 'image/jpeg';
          break;
        case 'png':
          mimeType = 'image/png';
          break;
        default:
          continue;
      }

      final bytes = await file.readAsBytes();

      if (!mounted || bytes.isEmpty) continue;

      debugPrint(
        'Shared file received: ${file.uri.pathSegments.last}, '
        'Size: ${bytes.length} bytes',
      );

      final navigator = _navigatorKey.currentState;

      if (navigator == null) {
        debugPrint('Navigator is not ready.');
        continue;
      }

      await navigator.push(
        MaterialPageRoute(
          builder: (_) => SharedFilePreviewScreen(
            fileBytes: bytes,
            fileName: file.uri.pathSegments.last,
            mimeType: mimeType,
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _shareSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Aljazeera Print',
      locale: _locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueAccent),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
