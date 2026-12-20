import 'dart:io';

import 'package:e_viewer_core/e_viewer_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('the library has one public entry point', () {
    expect(const LibraryRoot(), isA<LibraryRoot>());
    final files = Directory('lib').listSync().whereType<File>();
    expect(files.map((file) => p.basename(file.path)), ['e_viewer_core.dart']);
    final exports = File(
      'lib/e_viewer_core.dart',
    ).readAsLinesSync().where((line) => line.startsWith('export '));
    expect(exports, ["export 'src/library_root.dart' show LibraryRoot;"]);
  });

  test(
    'library imports no feature models, repositories or state outside its module',
    () {
      final imports = RegExp(r'''(?:import|export)\s+['"]([^'"]+)['"]''');
      final source = Directory('lib/src').absolute;
      for (final file in source.listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.dart')) continue;
        for (final match in imports.allMatches(file.readAsStringSync())) {
          final uri = match.group(1)!;
          if (uri.startsWith('package:e_viewer_core/')) {
            expect(
              uri,
              startsWith('package:e_viewer_core/src/'),
              reason: file.path,
            );
          } else if (!uri.startsWith('dart:') && !uri.startsWith('package:')) {
            final resolved = file.absolute.uri.resolve(uri).toFilePath();
            expect(
              p.isWithin(p.normalize(source.path), resolved),
              isTrue,
              reason: file.path,
            );
          }
        }
      }
    },
  );
}
