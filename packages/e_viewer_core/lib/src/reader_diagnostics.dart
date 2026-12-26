import 'dart:convert';

/// Build-time permission to offer opt-in recording, not consent to record.
const readerDiagnostics = bool.fromEnvironment('EVIEWER_READER_DIAGNOSTICS');

enum TraceScenario { resume, contents, crossing }

enum TraceResult { jumped, normal, stalled }

enum TraceContact { held, released, unknown }

/// Decode a small closed protocol, never a general ReaderBridge message.
/// Keep only validated values; callers cannot pass arbitrary text to export.
class ReaderTraceReport {
  ReaderTraceReport._(this.elapsed, this.dropped, this._opening, this._rows);

  final int elapsed;
  final int dropped;
  final List<List<Object>> _opening;
  final List<List<Object>> _rows;

  int get events => _rows.length;
  int get writes => _rows.where((row) => row[1] == 'write').length;

  static const _phases = {'held', 'released', 'still', 'unknown'};
  static const _kinds = {
    'open',
    'resume',
    'continuous',
    'paged',
    'link',
    'toc',
    'repeat',
    'fragment',
    'another',
    'fraction',
    'layout',
    'reflow',
    'resize',
    'invalid',
    'measure',
    'remeasure',
    'restore',
    'adjust',
    'resizeAbove',
    'resizeLine',
    'insert',
    'position',
    'write',
    'skip',
    'read1',
    'read2',
    'visible',
    'cross',
    'gap',
    'image',
    'imageStart',
    'line',
    'lineStart',
    'lost',
    'down',
    'move',
    'up',
    'cancel',
    'scroll',
    'scrollEnd',
    'quiet',
    'evict',
    'want',
    'prepare',
    'prepared',
    'mount',
    'show',
    'failed',
    'retry',
    'reserved',
    'noReserve',
    'land',
    'stale',
    'discard',
    'cached',
    'staleSlot',
    'absent',
    'missingPrev',
    'noEarlier',
    'superseded',
    'window',
  };

  static bool _integer(Object? n, int lo, int hi) =>
      n is int && n >= lo && n <= hi;

  static List<List<Object>>? _read(Object? value, int limit, int elapsed) {
    if (value is! List || value.length > limit) return null;
    final out = <List<Object>>[];
    var previous = 0;
    for (final row in value) {
      if (row is! List ||
          row.length != 8 ||
          !_integer(row[0], previous, elapsed) ||
          !_kinds.contains(row[1]) ||
          !_phases.contains(row[2]) ||
          !_integer(row[3], 0, 100000) ||
          !(row[4] is int && (row[4] == 9 || _integer(row[4], -2, 2))) ||
          !row.skip(5).every((n) => _integer(n, -10000000, 10000000))) {
        return null;
      }
      previous = row[0] as int;
      out.add(List<Object>.of(row.cast<Object>()));
    }
    return out;
  }

  static ReaderTraceReport? parse(Map<String, Object?> data, int length) {
    if (length > 65536 || data.length != 5 || data['type'] != 'readerTrace') {
      return null;
    }
    final elapsed = data['elapsed'], dropped = data['dropped'];
    if (elapsed is! int ||
        !_integer(elapsed, 0, 60000) ||
        dropped is! int ||
        !_integer(dropped, 0, 10000000)) {
      return null;
    }
    final opening = _read(data['opening'], 24, elapsed);
    final rows = _read(data['rows'], 512, elapsed);
    if (opening == null || rows == null || opening.isEmpty) return null;
    return ReaderTraceReport._(elapsed, dropped, opening, rows);
  }

  String preview(
    TraceScenario scenario,
    TraceResult result,
    TraceContact contact,
  ) => jsonEncode({
    'schema': 'reader-trace-1',
    'planned': scenario.name,
    'result': result.name,
    'contact': contact.name,
    'elapsed': elapsed,
    'dropped': dropped,
    'truncated': dropped > 0,
    'columns': ['ms', 'event', 'gesture', 'nav', 'relative', 'a', 'b', 'c'],
    'opening': _opening,
    'rows': _rows,
  });
}
