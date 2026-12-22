import 'package:e_viewer_core/e_viewer_core.dart';
import 'package:eviewer/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('cold start goes directly to the localized library', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('zh', 'TW')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(const EViewerApp());
    await tester.pump();
    expect(find.byType(LibraryRoot), findsOneWidget);
    expect(find.text('書庫'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    expect(
      Navigator.of(tester.element(find.byType(LibraryRoot))).canPop(),
      isFalse,
    );
  });

  test(
    'the host bundles the reader and offline fallback as package assets',
    () async {
      const prefix = 'packages/e_viewer_core/assets/';
      for (final asset in [
        'library_reader/index.html',
        'library_reader/reader.js',
        'library_reader/reader_style.js',
        'library_reader/vendor/fflate.js',
        'library_reader/vendor/LICENSE.fflate',
        'foliate/view.js',
        'foliate/vendor/zip.js',
        'foliate/vendor/LICENSE.zip.js',
        'foliate/LICENSE',
      ]) {
        final data = await rootBundle.load('$prefix$asset');
        expect(data.lengthInBytes, greaterThan(0), reason: asset);
      }
    },
  );
}
