import 'dart:convert';
import 'dart:async';

import '../reader_asset_server.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../data/library_database.dart';
import '../data/library_repository.dart';
import '../library_text.dart';
import '../reader_progress_writer.dart';

/// A book-scoped WebView with persisted layout and serialized position writes.
class LibraryReaderScreen extends StatefulWidget {
  const LibraryReaderScreen({
    super.key,
    required this.book,
    required this.repository,
  });

  final LocalBook book;
  final LibraryRepository repository;

  @override
  State<LibraryReaderScreen> createState() => _LibraryReaderScreenState();
}

class _ReaderTheme {
  const _ReaderTheme(this.label, this.foreground, this.background);

  final String label;
  final Color foreground;
  final Color background;
}

const List<_ReaderTheme> _themes = <_ReaderTheme>[
  _ReaderTheme('Light', Color(0xFF1C1C1E), Color(0xFFFFFFFF)),
  _ReaderTheme('Sepia', Color(0xFF3B2F20), Color(0xFFF4ECD8)),
  _ReaderTheme('Dark', Color(0xFFD6D6D6), Color(0xFF121212)),
];

class _LibraryReaderScreenState extends State<LibraryReaderScreen>
    with WidgetsBindingObserver {
  late final WebViewController _controller;
  ReaderAssetServer? _server;

  bool _showChrome = true;
  bool _opened = false;
  String _title = '';
  String? _chapter;
  double _fraction = 0;
  final List<Map<String, dynamic>> _toc = [];
  String? _cfi;
  String? _error;
  late final ReaderProgressWriter _progressWriter;
  Timer? _openTimer;
  Future<void> _saves = Future<void>.value();
  bool _leaving = false;
  bool _allowPop = false;
  String t(String en, String zh) => libraryText(context, en, zh);

  bool _scrolled = false;
  bool _animated = true;
  double _marginInline = 6;
  double _marginBlock = 40;
  double _fontSize = 100;
  double _lineHeight = 1.6;
  int _themeIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fraction = widget.book.progress;
    _cfi = widget.book.lastLocation;
    _title = widget.book.title;
    _progressWriter = ReaderProgressWriter(
      (cfi, fraction) =>
          widget.repository.saveProgress(widget.book.id, cfi, fraction),
      onError: (error) {
        if (mounted) _fail('${t('Unable to save progress', '無法儲存進度')}: $error');
      },
    );
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(false)
      ..addJavaScriptChannel('ReaderBridge', onMessageReceived: _onMessage)
      ..setOnConsoleMessage(
        (message) => _log('console.${message.level.name}: ${message.message}'),
      );
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      _openTimer?.cancel();
      _openTimer = Timer(const Duration(seconds: 40), () {
        if (mounted && !_opened) {
          _fail(
            t(
              'Opening timed out. Check that this EPUB is supported.',
              '開啟逾時，請確認 EPUB 格式受支援。',
            ),
          );
        }
      });
      final saved = await widget.repository.preference('reader');
      if (saved != null) {
        try {
          final settings = jsonDecode(saved) as Map<String, dynamic>;
          _marginInline = ((settings['marginInline'] as num?)?.toDouble() ?? 6)
              .clamp(0, 25);
          _marginBlock = ((settings['marginBlock'] as num?)?.toDouble() ?? 40)
              .clamp(0, 120);
          _fontSize = ((settings['fontSize'] as num?)?.toDouble() ?? 100).clamp(
            60,
            220,
          );
          _lineHeight = ((settings['lineHeight'] as num?)?.toDouble() ?? 1.6)
              .clamp(1, 2.6);
          _scrolled = settings['scrolled'] == true;
          _animated = settings['animated'] != false;
          _themeIndex = ((settings['theme'] as num?)?.toInt() ?? 0).clamp(0, 2);
        } on FormatException {
          /* Use defaults for invalid saved preferences. */
        }
      }
      if (!mounted) return;
      final server = await ReaderAssetServer.start(
        book: widget.repository.file(widget.book.filePath),
      );
      if (!mounted) {
        await server.close();
        return;
      }
      _server = server;
      await _controller.setNavigationDelegate(
        NavigationDelegate(
          // A link in a book must not be able to take the WebView anywhere
          // else: the only thing it may load is the page this server serves.
          onNavigationRequest: (request) =>
              request.url.startsWith('blob:') ||
                  request.url == 'about:blank' ||
                  (Uri.tryParse(request.url)?.scheme == 'http' &&
                      Uri.parse(request.url).origin == server.origin)
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
          onWebResourceError: (error) =>
              _log('resource error: ${error.description}'),
        ),
      );
      await _controller.loadRequest(server.readerUri);
    } catch (error) {
      _fail('$error');
    }
  }

  void _fail(String error) {
    if (mounted) {
      setState(() {
        _error = error;
        _showChrome = true;
      });
    }
  }

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    _openTimer?.cancel();
    try {
      await _progressWriter.flush();
    } catch (_) {
      _leaving = false;
      return;
    }
    await _saves;
    if (!mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(_progressWriter.flush().catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _openTimer?.cancel();
    _progressWriter.dispose();
    unawaited(_server?.close());
    super.dispose();
  }

  void _log(String line) {
    debugPrint('EPUB reader: $line');
  }

  void _onMessage(JavaScriptMessage message) {
    if (!mounted || _leaving) return;
    final Map<String, Object?> decoded;
    try {
      final json = jsonDecode(message.message);
      if (json is! Map<String, Object?>) return;
      decoded = json;
    } on FormatException {
      return;
    }
    switch (decoded['type']) {
      case 'ready':
        _log('${decoded['userAgent']}');
        _pushSettings();
        _runJavaScript(
          'window.reader.open(${jsonEncode(_server!.bookPath)}, ${jsonEncode(_cfi)})',
        );
      case 'opened':
        _openTimer?.cancel();
        _log(
          'opened in ${decoded['elapsedMs']} ms (${decoded['decompression']}), '
          '${decoded['sections']} sections, '
          'fixedLayout=${decoded['fixedLayout']}',
        );
        setState(() {
          _opened = true;
          _showChrome = false;
          _title = widget.book.title;
          _toc.clear();
          final toc = decoded['toc'];
          if (toc is List) _toc.addAll(toc.whereType<Map<String, dynamic>>());
        });
      case 'relocate':
        final fraction = decoded['fraction'];
        if (fraction is! num || !fraction.isFinite) return;
        setState(() {
          _fraction = fraction.toDouble().clamp(0, 1);
          _cfi = decoded['cfi'] as String?;
          _chapter = decoded['chapter'] as String?;
        });
        _progressWriter.update(_cfi, _fraction);
      case 'tap':
        setState(() => _showChrome = !_showChrome);
      case 'image':
        setState(() => _showChrome = false);
      case 'error':
        _fail('${decoded['message']}');
    }
  }

  static String _css(Color color) {
    final rgb = color.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0')}';
  }

  Future<void> _runJavaScript(String script) async {
    try {
      await _controller.runJavaScript(script);
    } catch (error) {
      _fail('$error');
    }
  }

  Future<void> _pushSettings() {
    final theme = _themes[_themeIndex];
    final settings = <String, Object>{
      'flow': _scrolled ? 'scrolled' : 'paginated',
      'animated': _animated,
      'marginInline': _marginInline,
      'marginBlock': _marginBlock,
      'fontSize': _fontSize,
      'lineHeight': _lineHeight,
      'foreground': _css(theme.foreground),
      'background': _css(theme.background),
    };
    return _runJavaScript('window.reader.apply(${jsonEncode(settings)})');
  }

  void _update(VoidCallback change) {
    setState(change);
    _pushSettings();
    final settings = jsonEncode({
      'marginInline': _marginInline,
      'marginBlock': _marginBlock,
      'fontSize': _fontSize,
      'lineHeight': _lineHeight,
      'scrolled': _scrolled,
      'animated': _animated,
      'theme': _themeIndex,
    });
    _saves = _saves
        .then((_) => widget.repository.savePreference('reader', settings))
        .catchError((Object error) => _fail('$error'));
  }

  @override
  Widget build(BuildContext context) {
    final theme = _themes[_themeIndex];
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leave());
      },
      child: Scaffold(
        backgroundColor: theme.background,
        body: SafeArea(
          child: Stack(
            children: <Widget>[
              Positioned.fill(child: WebViewWidget(controller: _controller)),
              if (!_opened && _error == null)
                const Positioned.fill(
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_error != null)
                Positioned.fill(
                  child: ColoredBox(
                    color: theme.background,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              t('Unable to read this book', '無法閱讀這本書'),
                              style: TextStyle(color: theme.foreground),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              style: TextStyle(color: theme.foreground),
                            ),
                            TextButton(
                              onPressed: () async {
                                await _server?.close();
                                if (!mounted) return;
                                setState(() {
                                  _error = null;
                                  _opened = false;
                                });
                                await _start();
                              },
                              child: Text(t('Retry', '重試')),
                            ),
                            TextButton(
                              onPressed: _leave,
                              child: Text(t('Back to library', '返回書庫')),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (_showChrome) ...<Widget>[
                Positioned(top: 0, left: 0, right: 0, child: _buildTopBar()),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: _buildBottomBar(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Material(
      elevation: 2,
      child: Row(
        children: <Widget>[
          BackButton(onPressed: _leave),
          Expanded(
            child: Text(
              _title.isEmpty ? t('Opening…', '開啟中…') : _title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: t('Layout', '閱讀設定'),
            icon: const Icon(Icons.text_fields),
            onPressed: _opened && _error == null ? _openLayoutSheet : null,
          ),
          IconButton(
            tooltip: t('Contents', '目錄'),
            icon: const Icon(Icons.list),
            onPressed: _opened ? _openContents : null,
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Material(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Slider(
              value: _fraction.clamp(0, 1),
              onChanged: _opened && _error == null
                  ? (value) => setState(() => _fraction = value)
                  : null,
              onChangeEnd: (value) =>
                  _runJavaScript('window.reader.goToFraction($value)'),
            ),
            Text(
              '${(_fraction * 100).toStringAsFixed(1)}%'
              '${_chapter == null ? '' : ' · $_chapter'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  void _openContents() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          children: [
            ListTile(title: Text(t('Contents', '目錄'))),
            for (final item in _toc)
              ListTile(
                contentPadding: EdgeInsets.only(
                  left: 16 + ((item['depth'] as num?)?.toDouble() ?? 0) * 16,
                  right: 16,
                ),
                title: Text(item['label'] as String? ?? ''),
                onTap: () {
                  Navigator.pop(context);
                  _runJavaScript(
                    'window.reader.goTo(${jsonEncode(item['href'])})',
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  void _openLayoutSheet() {
    showModalBottomSheet<void>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          void change(VoidCallback fn) {
            _update(fn);
            setSheetState(() {});
          }

          Widget slider(
            String label,
            double value,
            double min,
            double max,
            ValueChanged<double> onChanged,
          ) {
            return Row(
              children: <Widget>[
                SizedBox(width: 120, child: Text(label)),
                Expanded(
                  child: Slider(
                    value: value,
                    min: min,
                    max: max,
                    onChanged: (v) => change(() => onChanged(v)),
                  ),
                ),
                SizedBox(width: 44, child: Text(value.toStringAsFixed(1))),
              ],
            );
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    slider(
                      t('Side margin %', '左右邊距 %'),
                      _marginInline,
                      0,
                      25,
                      (v) => _marginInline = v,
                    ),
                    slider(
                      t('Top/bottom px', '上下邊距 px'),
                      _marginBlock,
                      0,
                      120,
                      (v) => _marginBlock = v,
                    ),
                    slider(
                      t('Font size %', '字級 %'),
                      _fontSize,
                      60,
                      220,
                      (v) => _fontSize = v,
                    ),
                    slider(
                      t('Line height', '行距'),
                      _lineHeight,
                      1,
                      2.6,
                      (v) => _lineHeight = v,
                    ),
                    SwitchListTile(
                      title: Text(t('Scroll instead of pages', '捲動閱讀')),
                      value: _scrolled,
                      onChanged: (v) => change(() => _scrolled = v),
                    ),
                    SwitchListTile(
                      title: Text(t('Slide animation', '滑動翻頁動畫')),
                      value: _animated,
                      onChanged: (v) => change(() => _animated = v),
                    ),
                    SegmentedButton<int>(
                      segments: <ButtonSegment<int>>[
                        for (var i = 0; i < _themes.length; i++)
                          ButtonSegment<int>(
                            value: i,
                            label: Text(
                              t(_themes[i].label, ['淺色', '米色', '深色'][i]),
                            ),
                          ),
                      ],
                      selected: <int>{_themeIndex},
                      onSelectionChanged: (s) =>
                          change(() => _themeIndex = s.first),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
