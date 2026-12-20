import 'dart:convert';
import 'dart:io';

import 'package:e_viewer_core/src/reader_asset_server.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeBundle extends CachingAssetBundle {
  _FakeBundle(this.files);

  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    final content = files[key];
    if (content == null) {
      throw StateError('Unable to load asset: $key');
    }
    return ByteData.sublistView(utf8.encode(content));
  }
}

void main() {
  late Directory tempDir;
  late File book;
  late ReaderAssetServer server;
  late HttpClient client;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('reader_asset_server');
    book = File('${tempDir.path}/book.epub');
    await book.writeAsBytes(<int>[0x50, 0x4B, 0x03, 0x04, 1, 2, 3]);
    server = await ReaderAssetServer.start(
      book: book,
      bundle: _FakeBundle(<String, String>{
        'packages/e_viewer_core/assets/library_reader/index.html':
            '<!DOCTYPE html>',
        'packages/e_viewer_core/assets/foliate/view.js': 'export {}',
        'packages/e_viewer_core/assets/foliate/vendor/zip.js': 'export {}',
        'packages/e_viewer_core/assets/tag_catalog.bin': 'not for the reader',
      }),
    );
    client = HttpClient();
  });

  tearDown(() async {
    client.close(force: true);
    await server.close();
    await tempDir.delete(recursive: true);
  });

  Future<HttpClientResponse> get(String path) async {
    final request = await client.getUrl(Uri.parse('${server.origin}$path'));
    return request.close();
  }

  String tokenPrefix() => server.bookPath.replaceAll('/book.epub', '');

  test('binds to loopback only', () {
    expect(Uri.parse(server.origin).host, '127.0.0.1');
  });

  test('serves the reader page with the content security policy', () async {
    final response = await get(server.readerUri.path);
    expect(response.statusCode, HttpStatus.ok);
    expect(response.headers.contentType?.mimeType, 'text/html');
    expect(
      response.headers.value('content-security-policy'),
      ReaderAssetServer.contentSecurityPolicy,
    );
    await response.drain<void>();
  });

  test('serves modules as javascript, including nested ones', () async {
    for (final path in <String>['/foliate/view.js', '/foliate/vendor/zip.js']) {
      final response = await get('${tokenPrefix()}$path');
      expect(response.statusCode, HttpStatus.ok, reason: path);
      expect(response.headers.contentType?.mimeType, 'text/javascript');
      await response.drain<void>();
    }
  });

  test('serves the book bytes', () async {
    final response = await get(server.bookPath);
    expect(response.statusCode, HttpStatus.ok);
    final bytes = await response.fold<List<int>>(
      <int>[],
      (all, chunk) => all..addAll(chunk),
    );
    expect(bytes, await book.readAsBytes());
  });

  test('answers nothing without the session token', () async {
    for (final path in <String>[
      '/library_reader/index.html',
      '/book.epub',
      '/0000/book.epub',
      '/',
    ]) {
      final response = await get(path);
      expect(response.statusCode, HttpStatus.notFound, reason: path);
      await response.drain<void>();
    }
  });

  test('serves only the reader folders, even with the token', () async {
    for (final path in <String>[
      '/tag_catalog.bin',
      '/foliate/../tag_catalog.bin',
      '/foliate/%2e%2e/tag_catalog.bin',
      '/foliate/missing.js',
      '/library_reader/index.html.bak',
    ]) {
      final response = await get('${tokenPrefix()}$path');
      expect(response.statusCode, HttpStatus.notFound, reason: path);
      await response.drain<void>();
    }
  });

  test('refuses anything but GET', () async {
    final request = await client.postUrl(
      Uri.parse('${server.origin}${server.bookPath}'),
    );
    final response = await request.close();
    expect(response.statusCode, HttpStatus.notFound);
    await response.drain<void>();
  });
}
