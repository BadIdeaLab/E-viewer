import 'dart:convert';
import 'dart:async';

import '../reader_session.dart';
import '../reader_diagnostics.dart';
import 'reader_diagnostic_controls.dart';
import 'package:flutter/material.dart';

import '../data/library_database.dart';
import '../data/library_repository.dart';
import '../library_text.dart';
import '../reader_preferences.dart';
import '../reader_progress_writer.dart';
import 'reader_settings_sheet.dart';
import 'reader_toolbar.dart';

/// A book-scoped WebView with persisted layout and serialized position writes.
class LibraryReaderScreen extends StatefulWidget {
  const LibraryReaderScreen({
    super.key,
    required this.book,
    required this.repository,
    this.scenario,
    this.createSession = ReaderSession.new,
  });

  final LocalBook book;
  final LibraryRepository repository;
  final TraceScenario? scenario;
  final ReaderSession Function() createSession;

  @override
  State<LibraryReaderScreen> createState() => _LibraryReaderScreenState();
}

class _LibraryReaderScreenState extends State<LibraryReaderScreen>
    with WidgetsBindingObserver {
  ReaderSession? _session;
  int _attempt = 0;
  bool _openingBook = false;
  bool _showChrome = false;
  bool _opened = false;
  String _title = '';
  String? _chapter;
  double _fraction = 0;
  final List<Map<String, dynamic>> _toc = [];
  String? _cfi;
  String? _error;
  late final ReaderProgressWriter _progressWriter;
  Timer? _openTimer;
  bool _leaving = false;
  bool _allowPop = false;
  String t(String en, String zh) => libraryText(context, en, zh);

  ReaderPreferences? _savedPreferences;
  ReaderPreferences get _preferences => _savedPreferences!;
  bool _fixedLayout = false;
  bool _editing = false;
  Color? _previewPaper;
  int _request = 0;
  Completer<bool>? _finishing;
  late bool _recording = readerDiagnostics && widget.scenario != null;
  final _report = ValueNotifier<ReaderTraceReport?>(null);
  Completer<ReaderTraceReport?>? _pendingTrace;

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
    unawaited(_start());
  }

  bool _accepts(ReaderSession session) =>
      mounted && !_leaving && _error == null && identical(session, _session);

  Future<void> _start() async {
    _openTimer = Timer(const Duration(seconds: 40), () {
      if (mounted && !_leaving && !_opened) {
        _fail(
          t(
            'Opening timed out. Check that this EPUB is supported.',
            '開啟逾時，請確認 EPUB 格式受支援。',
          ),
        );
      }
    });
    final attempt = ++_attempt;
    try {
      final saved = await widget.repository.preference('reader');
      if (!mounted || _leaving || _error != null || attempt != _attempt) return;
      final session = widget.createSession();
      setState(() {
        _savedPreferences = ReaderPreferences.decode(saved);
        _session = session;
      });
      await session.start(
        book: widget.repository.file(widget.book.filePath),
        paper: _preferences.colors.background,
        onMessage: (message) {
          if (_accepts(session)) _onMessage(message);
        },
        log: _log,
      );
    } catch (error) {
      if (attempt == _attempt && !_leaving && _error == null) _fail('$error');
    }
  }

  void _retry() {
    _discardTrace();
    final previous = _session;
    setState(() {
      _session = null;
      _error = null;
      _opened = false;
      _openingBook = false;
      _showChrome = false;
    });
    unawaited(previous?.close());
    unawaited(_start());
  }

  void _fail(String error) {
    if (mounted) {
      _openTimer?.cancel();
      setState(() {
        _error = error;
        _showChrome = false;
      });
    }
  }

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    _discardTrace();
    _openTimer?.cancel();
    try {
      await _progressWriter.flush();
    } catch (_) {
      _leaving = false;
      return;
    }
    if (!mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      if (_recording || _report.value != null) setState(_discardTrace);
    }
    if (state != AppLifecycleState.resumed) {
      unawaited(_progressWriter.flush().catchError((Object _) {}));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _openTimer?.cancel();
    _discardTrace();
    _report.dispose();
    _progressWriter.dispose();
    unawaited(_session?.close());
    super.dispose();
  }

  void _discardTrace() {
    if (!_recording && _report.value == null && _pendingTrace == null) return;
    _recording = false;
    _report.value = null;
    final pending = _pendingTrace;
    if (pending != null && !pending.isCompleted) pending.complete(null);
    unawaited(
      _session
          ?.runJavaScript('void window.reader?.clearTrace()')
          .catchError((Object _) {}),
    );
  }

  Future<void> _reviewTrace() async {
    if (_pendingTrace != null || _leaving || widget.scenario == null) return;
    if (_recording) {
      final pending = _pendingTrace = Completer<ReaderTraceReport?>();
      ReaderTraceReport? report;
      try {
        await _session!.runJavaScript('void window.reader.stopTrace()');
        report = await pending.future.timeout(const Duration(seconds: 3));
      } on Object {
        // A missing diagnostic result must not put the reader in an error state.
      } finally {
        _pendingTrace = null;
      }
      if (!mounted || !_recording || _leaving) return;
      if (report == null) {
        setState(_discardTrace);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'No recording available. Arm again from the library.',
                '這次沒有可用記錄。請從書架重新啟用。',
              ),
            ),
          ),
        );
        return;
      }
      setState(() {
        _recording = false;
        _report.value = report;
      });
    }
    if (_report.value != null && mounted) {
      await showDialog<void>(
        context: context,
        builder: (_) => TraceReview(
          scenario: widget.scenario!,
          report: _report,
          clear: () => setState(_discardTrace),
        ),
      );
    }
  }

  void _log(String line) {
    if (readerDiagnostics) return;
    debugPrint('EPUB reader: $line');
  }

  void _onMessage(String message) {
    final Map<String, Object?> decoded;
    try {
      final json = jsonDecode(message);
      if (json is! Map<String, Object?>) return;
      decoded = json;
    } on FormatException {
      return;
    }
    final type = decoded['type'];
    if (!_opened && type != 'ready' && type != 'opened' && type != 'error') {
      return;
    }
    switch (type) {
      case 'readerTrace':
        final pending = _pendingTrace;
        if (_recording && pending != null && !pending.isCompleted) {
          pending.complete(ReaderTraceReport.parse(decoded, message.length));
        }
      case 'ready':
        if (_openingBook || _opened) return;
        _openingBook = true;
        _log('${decoded['userAgent']}');
        // Apply synchronously on the new document before starting navigation.
        _runJavaScript(
          'window.reader.apply(${jsonEncode(_preferences.webSettings)});'
          'void window.reader.open(${jsonEncode(_session!.bookPath)}, ${jsonEncode(_cfi)}, $_recording)',
        );
      case 'opened':
        if (!_openingBook || _opened) return;
        _openingBook = false;
        _openTimer?.cancel();
        _log(
          'opened in ${decoded['elapsedMs']} ms (${decoded['decompression']}), '
          '${decoded['sections']} sections, '
          'fixedLayout=${decoded['fixedLayout']}',
        );
        setState(() {
          _opened = true;
          _fixedLayout = decoded['fixedLayout'] == true;
          _showChrome = false;
          _title = widget.book.title;
          _toc.clear();
          final toc = decoded['toc'];
          if (toc is List) _toc.addAll(toc.whereType<Map<String, dynamic>>());
        });
      case 'relocate':
        if (_editing) return;
        final fraction = decoded['fraction'];
        if (fraction is! num || !fraction.isFinite) return;
        setState(() {
          _fraction = fraction.toDouble().clamp(0, 1);
          _cfi = decoded['cfi'] as String?;
          _chapter = decoded['chapter'] as String?;
        });
        _progressWriter.update(_cfi, _fraction);
      case 'previewFinished':
        final pending = _finishing;
        if (decoded['request'] == _request &&
            pending != null &&
            !pending.isCompleted) {
          pending.complete(decoded['ok'] == true);
        }
      case 'tap':
        if (_editing) return;
        setState(() => _showChrome = !_showChrome);
      case 'image':
        if (_editing) return;
        setState(() => _showChrome = false);
      case 'error':
        _fail('${decoded['message']}');
    }
  }

  Future<void> _runJavaScript(String script) async {
    final session = _session;
    if (session == null) return;
    try {
      await session.runJavaScript(script);
    } catch (error) {
      if (_accepts(session)) _fail('$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = _savedPreferences?.colors;
    final paper =
        _previewPaper ??
        theme?.background ??
        Theme.of(context).scaffoldBackgroundColor;
    final ink = theme?.foreground ?? Theme.of(context).colorScheme.onSurface;
    final session = _session;
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leave());
      },
      child: Scaffold(
        backgroundColor: paper,
        body: SafeArea(
          child: Stack(
            children: <Widget>[
              if (session != null)
                Positioned.fill(
                  key: ObjectKey(session),
                  child: ExcludeSemantics(
                    excluding: !_opened || _error != null,
                    child: IgnorePointer(
                      ignoring: !_opened || _editing || _error != null,
                      child: session.buildView(),
                    ),
                  ),
                ),
              if (!_opened && _error == null)
                Positioned.fill(
                  child: ColoredBox(
                    color: paper,
                    child: _OpeningCover(ink: ink, onBack: _leave),
                  ),
                ),
              if (_error != null)
                Positioned.fill(
                  child: ColoredBox(
                    color: paper,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              t('Unable to read this book', '無法閱讀這本書'),
                              style: TextStyle(color: ink),
                            ),
                            const SizedBox(height: 12),
                            Text(_error!, style: TextStyle(color: ink)),
                            TextButton(
                              onPressed: _retry,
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
              if (_opened &&
                  _error == null &&
                  _showChrome &&
                  !_editing) ...<Widget>[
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
    return ReaderToolbar(
      colors: _preferences.colors,
      isTop: true,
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
          if (_recording || _report.value != null)
            IconButton(
              tooltip: _recording
                  ? t('Stop and review', '停止並查看記錄')
                  : t('Review summary', '查看摘要'),
              icon: Icon(
                _recording ? Icons.monitor_heart : Icons.fact_check_outlined,
              ),
              onPressed: _opened ? _reviewTrace : null,
            ),
          IconButton(
            tooltip: t('Themes & settings', '主題與設定'),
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
    return ReaderToolbar(
      colors: _preferences.colors,
      isTop: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (_recording || _report.value != null)
              TextButton.icon(
                onPressed: _opened ? _reviewTrace : null,
                icon: const Icon(Icons.monitor_heart_outlined),
                label: Text(
                  t('Review before leaving · cleared on exit', '離開會清除記錄，點此查看'),
                ),
              ),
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

  // runJavaScript only dispatches the call. Keep relocation muted until the
  // serialized WebView renderer has applied the final draft or rolled it back.
  Future<bool> _finishPreview() async {
    final pending = _finishing = Completer<bool>();
    final request = ++_request;
    final settings = jsonEncode(_preferences.webSettings);
    try {
      await _session!.runJavaScript(
        'void window.reader.finishPreview($settings, $request)',
      );
      return await pending.future.timeout(const Duration(seconds: 45));
    } catch (_) {
      return false;
    } finally {
      _finishing = null;
    }
  }

  Future<void> _openLayoutSheet() async {
    if (_editing || _leaving) return;
    setState(() => _editing = true);
    var previewed = false;
    try {
      final result = await showReaderSettings(
        context: context,
        current: _preferences,
        fixedLayout: _fixedLayout,
        onPreview: (draft) {
          if (!mounted || !_editing) return;
          previewed = true;
          final paper = draft.colors.background;
          if (_previewPaper != paper) setState(() => _previewPaper = paper);
          unawaited(
            _runJavaScript(
              'void window.reader.preview(${jsonEncode(draft.webSettings)})',
            ),
          );
        },
        onSave: (draft) =>
            widget.repository.savePreference('reader', draft.encode()),
      );
      if (!mounted) return;
      if (result != null) _savedPreferences = result;
      if (previewed || result != null) {
        setState(() => _previewPaper = null);
        final ok = await _finishPreview();
        if (!ok && mounted) {
          _fail(
            result == null
                ? t(
                    'Could not restore the page. Reopen the book.',
                    '無法恢復原本的畫面，請重新開書。',
                  )
                : t(
                    'Settings saved. Reopen the book to apply them.',
                    '設定已儲存，但畫面未能更新，請重新開書。',
                  ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }
}

/// Delay only the loading hint, never the book. A fast open stays plain.
class _OpeningCover extends StatefulWidget {
  const _OpeningCover({required this.ink, required this.onBack});

  final Color ink;
  final VoidCallback onBack;

  @override
  State<_OpeningCover> createState() => _OpeningCoverState();
}

class _OpeningCoverState extends State<_OpeningCover> {
  late final Timer _hint;
  bool _waiting = false;

  @override
  void initState() {
    super.initState();
    _hint = Timer(const Duration(milliseconds: 400), () {
      setState(() => _waiting = true);
    });
  }

  @override
  void dispose() {
    _hint.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (_waiting)
          Center(child: CircularProgressIndicator(color: widget.ink)),
        if (_waiting)
          Align(
            alignment: AlignmentDirectional.topStart,
            child: BackButton(color: widget.ink, onPressed: widget.onBack),
          ),
      ],
    );
  }
}
