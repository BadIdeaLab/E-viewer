import 'dart:io';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'reader_asset_server.dart';

/// Owns one loopback server and one native view for a single opening attempt.
class ReaderSession {
  final _controller = WebViewController();
  ReaderAssetServer? _server;
  bool _closed = false;

  String get bookPath => _server!.bookPath;

  Widget buildView() => WebViewWidget(controller: _controller);

  Future<void> start({
    required File book,
    required Color paper,
    required ValueChanged<String> onMessage,
    required ValueChanged<String> log,
  }) async {
    final server = await ReaderAssetServer.start(book: book);
    if (_closed) {
      await server.close();
      return;
    }
    _server = server;
    await _controller.setBackgroundColor(paper);
    await _controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await _controller.enableZoom(false);
    await _controller.addJavaScriptChannel(
      'ReaderBridge',
      onMessageReceived: (message) => onMessage(message.message),
    );
    await _controller.setOnConsoleMessage(
      (message) => log('console.${message.level.name}: ${message.message}'),
    );
    await _controller.setNavigationDelegate(
      NavigationDelegate(
        // Keep navigation inside this book's loopback origin.
        onNavigationRequest: (request) =>
            request.url.startsWith('blob:') ||
                request.url == 'about:blank' ||
                (Uri.tryParse(request.url)?.scheme == 'http' &&
                    Uri.parse(request.url).origin == server.origin)
            ? NavigationDecision.navigate
            : NavigationDecision.prevent,
        onWebResourceError: (error) =>
            log('resource error: ${error.description}'),
      ),
    );
    if (!_closed) await _controller.loadRequest(server.readerUri);
  }

  Future<void> runJavaScript(String script) =>
      _controller.runJavaScript(script);

  Future<void> close() async {
    _closed = true;
    await _server?.close();
  }
}
