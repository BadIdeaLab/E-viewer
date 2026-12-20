import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:e_viewer_core/src/reader_asset_server.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// A package's own test bundle omits the prefix added by a consuming app.
class _PackageTestBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) {
    const prefix = 'packages/e_viewer_core/';
    if (!key.startsWith(prefix)) throw ArgumentError.value(key);
    return rootBundle.load(key.substring(prefix.length));
  }
}

Future<void> _runBrowserCheck(
  File book,
  String mode, {
  bool userBook = false,
  bool gestures = false,
  bool illustrations = false,
  bool scroll = false,
}) async {
  final server = await ReaderAssetServer.start(
    book: book,
    bundle: _PackageTestBundle(),
  );
  try {
    final result = await Process.run('node', [
      'tool/library_reader_browser_check.mjs',
      '--mode=$mode',
      '--url=${server.readerUri}',
      '--book=${server.bookPath}',
      if (userBook) '--user-book=true',
      if (gestures) '--gestures=true',
      if (illustrations) '--illustrations=true',
      if (scroll) '--scroll=true',
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, contains('"cspViolations":0'));
  } finally {
    await server.close();
  }
}

// Opt in on a host with Node 22+ and Chromium (Edge is detected on Windows):
// flutter test --dart-define=RUN_READER_BROWSER_TESTS=true test/library/reader_browser_test.dart
// READER_BROWSER can point to a different Chromium executable.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const enabled = bool.fromEnvironment('RUN_READER_BROWSER_TESTS');
  for (final mode in [
    'native',
    'partial',
    'missing',
    'legacy',
    'touch-ltr',
    'touch-rtl',
    'illustrations',
    'continuous',
  ]) {
    test(
      mode == 'continuous'
          ? 'continuous scrolling with reflow, touch and CFI restoration'
          : mode.startsWith('touch-')
          ? 'real pointer interactions with $mode'
          : 'real reader opens, turns and restores with $mode compression API',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'reader_browser_',
        );
        try {
          final archive = Archive();
          void add(String name, String content) {
            final bytes = utf8.encode(content);
            archive.addFile(ArchiveFile(name, bytes.length, bytes));
          }

          add('mimetype', 'application/epub+zip');
          add('META-INF/container.xml', '''
          <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
            <rootfiles><rootfile full-path="OPS/book.opf" media-type="application/oebps-package+xml"/></rootfiles>
          </container>''');
          final shortChapters = mode == 'continuous'
              ? ['three', 'four', 'five', 'six']
              : <String>[];
          for (final name in shortChapters) {
            add('OPS/$name.xhtml', '''
            <html xmlns="http://www.w3.org/1999/xhtml"><head><title>$name</title></head>
            <body><p>Short chapter $name.</p></body></html>''');
          }
          add('OPS/book.opf', '''
          <package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id">
            <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
              <dc:identifier id="id">urn:uuid:e-viewer-reader-test</dc:identifier>
              <dc:title>Compatibility Test</dc:title><dc:language>en</dc:language>
              <meta property="dcterms:modified">2026-11-06T00:00:00Z</meta>
            </metadata>
            <manifest>
              <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
              <item id="one" href="one.xhtml" media-type="application/xhtml+xml"/>
              <item id="two" href="two.xhtml" media-type="application/xhtml+xml"/>
              ${shortChapters.map((name) => '<item id="$name" href="$name.xhtml" media-type="application/xhtml+xml"/>').join()}
              <item id="image" href="image.svg" media-type="image/svg+xml"/>
            </manifest>
            <spine page-progression-direction="${mode == 'touch-rtl' ? 'rtl' : 'ltr'}">
              <itemref idref="one"/><itemref idref="two"/>
              ${shortChapters.map((name) => '<itemref idref="$name"/>').join()}
            </spine>
          </package>''');
          add('OPS/nav.xhtml', '''
          <html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
          <head><title>Contents</title></head><body><nav epub:type="toc"><ol>
          <li><a href="one.xhtml">Chapter one</a></li><li><a href="two.xhtml">Chapter two</a></li>
          </ol></nav></body></html>''');
          final paragraphs = List.generate(
            // With only one text chapter, keep page-end progress precise
            // enough for the same 80% jump check as the two-chapter book.
            mode == 'illustrations' ? 240 : 70,
            (i) =>
                '<p>Paragraph $i. Reading text verifies that pagination, raw DEFLATE decoding and CFI restoration work correctly. 繁體中文閱讀測試。</p>',
          ).join();
          for (final name in ['one', 'two']) {
            final imageOnly = mode == 'illustrations' && name == 'one';
            add(
              'OPS/$name.xhtml',
              '''
            <html xmlns="http://www.w3.org/1999/xhtml" dir="${mode == 'touch-rtl' ? 'rtl' : 'ltr'}"><head><title>Chapter $name</title></head>
            <body>${imageOnly ? '<div style="display:flex;height:90vh;page-break-before:always;page-break-after:always;page-break-inside:avoid"><img src="image.svg"/></div>' : '<h1>Chapter $name</h1><img src="image.svg" width="80" height="80"/>$paragraphs'}</body></html>''',
            );
          }
          add(
            'OPS/image.svg',
            '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="80"><rect width="80" height="80" fill="#6699cc"/></svg>',
          );
          final book = await File(
            '${directory.path}/book.epub',
          ).writeAsBytes(ZipEncoder().encode(archive));
          await _runBrowserCheck(
            book,
            mode.startsWith('touch-') ||
                    mode == 'illustrations' ||
                    mode == 'continuous'
                ? 'legacy'
                : mode,
            gestures: mode.startsWith('touch-'),
            illustrations: mode == 'illustrations',
            scroll: mode == 'continuous',
          );
        } finally {
          await directory.delete(recursive: true);
        }
      },
      skip: enabled
          ? false
          : 'Opt-in browser check: RUN_READER_BROWSER_TESTS=true',
      timeout: const Timeout(Duration(seconds: 60)),
    );
  }
  final userBook = Platform.environment['READER_TEST_EPUB'];
  test(
    'user EPUB continuous scrolling and position restoration',
    () async {
      await _runBrowserCheck(
        File(userBook!),
        'legacy',
        userBook: true,
        scroll: true,
      );
    },
    skip: !enabled || userBook == null
        ? 'Opt-in: provide READER_TEST_EPUB and RUN_READER_BROWSER_TESTS=true'
        : false,
    timeout: const Timeout(Duration(seconds: 120)),
  );
  test(
    'user EPUB opens in the simulated WebView 101 environment',
    () async {
      final book = File(userBook!);
      expect(
        await book.exists(),
        isTrue,
        reason: 'READER_TEST_EPUB must be a local EPUB',
      );
      await _runBrowserCheck(book, 'legacy', userBook: true, gestures: true);
    },
    skip: !enabled || userBook == null
        ? 'Opt-in: provide READER_TEST_EPUB and RUN_READER_BROWSER_TESTS=true'
        : false,
    timeout: const Timeout(Duration(seconds: 120)),
  );
}
