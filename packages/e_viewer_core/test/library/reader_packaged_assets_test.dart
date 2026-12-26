import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'the packaged reader includes the engine, fallback and licenses',
    () async {
      for (final path in [
        'assets/foliate/LICENSE',
        'assets/foliate/view.js',
        'assets/foliate/epub.js',
        'assets/foliate/fixed-layout.js',
        'assets/foliate/vendor/zip.js',
        'assets/foliate/vendor/LICENSE.zip.js',
        'assets/library_reader/index.html',
        'assets/library_reader/reader.js',
        'assets/library_reader/reader_style.js',
        'assets/library_reader/compatibility.js',
        'assets/library_reader/gestures.js',
        'assets/library_reader/illustrations.js',
        'assets/library_reader/continuous_reader.js',
        'assets/library_reader/reader_trace.js',
        'assets/library_reader/scroll_chapter.js',
        'assets/library_reader/scroll_position.js',
        'assets/library_reader/compression.js',
        'assets/library_reader/vendor/fflate.js',
        'assets/library_reader/vendor/LICENSE.fflate',
      ]) {
        final asset = await rootBundle.load(path);
        expect(asset.lengthInBytes, greaterThan(0), reason: path);
      }
    },
  );
}
