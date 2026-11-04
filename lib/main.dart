import 'package:flutter/material.dart';
import 'features/id_photo/home_screen.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_localizations.dart';

void main() {
  runApp(const AljazeeraPrintApp()); 
}

class AljazeeraPrintApp extends StatefulWidget {
  const AljazeeraPrintApp({super.key});

  // دالة لتغيير اللغة من أي مكان في التطبيق
  static void setLocale(BuildContext context, Locale newLocale) {
    _AljazeeraPrintAppState? state =
        context.findAncestorStateOfType<_AljazeeraPrintAppState>();
    state?.setLocale(newLocale);
  }

  @override
  State<AljazeeraPrintApp> createState() => _AljazeeraPrintAppState();
}

class _AljazeeraPrintAppState extends State<AljazeeraPrintApp> {
  Locale _locale = const Locale('en'); // اللغة الافتراضية: الانجليزية

  void setLocale(Locale locale) {
    setState(() {
      _locale = locale;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Aljazeera Print',
      locale: _locale,
      supportedLocales: const [
        Locale('ar'), // العربية
        Locale('en'), // الإنجليزية
      ],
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