import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';

/// Serves only the reader assets and selected book over loopback.
///
/// The reader is native ES modules, and neither platform's WebView will load
/// those from `file://` — module scripts are fetched with CORS, and a file
/// origin is opaque. A real HTTP origin is the one thing both accept.
///
/// Loopback is reachable by every app on the device, so the port is chosen by
/// the OS and every path sits behind a per-session random token: without it
/// there is nothing here but 404s. The server lives exactly as long as the
/// reader screen that started it.
class ReaderAssetServer {
  ReaderAssetServer._(this._server, this._book, this._bundle, this._token);

  final HttpServer _server;
  final File _book;
  final AssetBundle _bundle;
  final String _token;

  /// Book content is untrusted: no scripts but our own, and no way out to the
  /// network. Sections are rendered from `blob:` URLs, which inherit this.
  static const String contentSecurityPolicy =
      "default-src 'self' blob:; "
      "script-src 'self'; "
      "style-src 'self' blob: 'unsafe-inline'; "
      "img-src 'self' blob: data:; "
      "font-src 'self' blob: data:; "
      "media-src 'self' blob: data:; "
      "connect-src 'self' blob: data:; "
      "frame-src blob: data:; "
      "object-src 'none'; "
      "form-action 'none'";

  // Only what the reader actually ships: no dots outside the extension, so
  // nothing can walk out of the two asset folders.
  static final RegExp _servableAsset = RegExp(
    r'^(foliate|library_reader)(/[a-z0-9_-]+)+\.(js|html)$',
  );

  static Future<ReaderAssetServer> start({
    required File book,
    AssetBundle? bundle,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final random = Random.secure();
    final token = List<String>.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final instance = ReaderAssetServer._(
      server,
      book,
      bundle ?? rootBundle,
      token,
    );
    server.listen(instance._handle);
    return instance;
  }

  String get origin => 'http://127.0.0.1:${_server.port}';

  Uri get readerUri => Uri.parse('$origin/$_token/library_reader/index.html');

  /// Path the reader page fetches the book from, relative to [origin].
  String get bookPath => '/$_token/book.epub';

  Future<void> close() => _server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    try {
      final segments = request.uri.pathSegments;
      if (request.method != 'GET' ||
          segments.length < 2 ||
          segments.first != _token) {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      response.headers
        ..set('Content-Security-Policy', contentSecurityPolicy)
        ..set('X-Content-Type-Options', 'nosniff')
        ..set('Cache-Control', 'no-store');

      final path = segments.skip(1).join('/');
      if (path == 'book.epub') {
        response.headers.contentType = ContentType('application', 'epub+zip');
        response.contentLength = await _book.length();
        await response.addStream(_book.openRead());
        return;
      }
      if (!_servableAsset.hasMatch(path)) {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      final ByteData data;
      try {
        data = await _bundle.load('packages/e_viewer_core/assets/$path');
      } on Object {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      // Module scripts are refused outright unless served as JavaScript.
      response.headers.contentType = path.endsWith('.js')
          ? ContentType('text', 'javascript', charset: 'utf-8')
          : ContentType.html;
      response.add(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } on Object {
      // The WebView dropping a connection mid-response is routine (it does so
      // whenever the page is torn down); there is nobody to report it to.
    } finally {
      await response.close().catchError((Object _) {});
    }
  }
}
