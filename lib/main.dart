import 'package:e_viewer_core/e_viewer_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

void main() => runApp(const EViewerApp());

class EViewerApp extends StatelessWidget {
  const EViewerApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF465A83);
    return MaterialApp(
      title: 'E-viewer',
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [
        Locale('en'),
        Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      ],
      theme: ThemeData(colorSchemeSeed: seed),
      darkTheme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.dark),
      home: const LibraryRoot(),
    );
  }
}
