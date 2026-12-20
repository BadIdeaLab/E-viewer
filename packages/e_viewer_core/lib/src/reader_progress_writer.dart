import 'dart:async';

typedef SaveReadingPosition =
    Future<void> Function(String? cfi, double fraction);

/// Coalesces turns while preserving write order. Flush before navigation away.
class ReaderProgressWriter {
  ReaderProgressWriter(this.save, {required this.onError});
  final SaveReadingPosition save;
  final void Function(Object error) onError;
  Timer? _timer;
  Future<void> _pending = Future<void>.value();
  String? _cfi;
  double _fraction = 0;
  bool _dirty = false;
  Object? _error;
  void update(String? cfi, double fraction) {
    if (!fraction.isFinite) return;
    _cfi = cfi;
    _fraction = fraction.clamp(0, 1);
    _dirty = true;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), _enqueue);
  }

  void _enqueue() {
    if (!_dirty) return;
    _dirty = false;
    final cfi = _cfi;
    final fraction = _fraction;
    _pending = _pending.then((_) async {
      try {
        await save(cfi, fraction);
        _error = null;
      } catch (error) {
        _error = error;
        onError(error);
      }
    });
  }

  Future<void> flush() async {
    _timer?.cancel();
    if (_error != null) _dirty = true;
    _enqueue();
    await _pending;
    if (_error != null) throw _error!;
  }

  void dispose() {
    _timer?.cancel();
    _enqueue();
  }
}
