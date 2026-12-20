import 'dart:async';
import 'package:e_viewer_core/src/reader_progress_writer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'rapid turns save the latest position and exit flushes immediately',
    (tester) async {
      final positions = <String?>[];
      final writer = ReaderProgressWriter((cfi, _) async {
        positions.add(cfi);
      }, onError: (_) {});
      writer.update('one', .1);
      writer.update('two', .2);
      await tester.pump(const Duration(milliseconds: 499));
      expect(positions, isEmpty);
      await writer.flush();
      expect(positions, ['two']);
      writer.dispose();
    },
  );
  testWidgets('slow writes cannot overwrite a newer position', (tester) async {
    final gate = Completer<void>();
    final positions = <String?>[];
    final writer = ReaderProgressWriter((cfi, _) async {
      if (cfi == 'one') await gate.future;
      positions.add(cfi);
    }, onError: (_) {});
    writer.update('one', .1);
    await tester.pump(const Duration(milliseconds: 500));
    writer.update('two', .2);
    final flushed = writer.flush();
    expect(positions, isEmpty);
    gate.complete();
    await flushed;
    expect(positions, ['one', 'two']);
    writer.dispose();
  });
  testWidgets(
    'failed writes report errors and flush retries the last position',
    (tester) async {
      var fail = true;
      final errors = <Object>[];
      final positions = <String?>[];
      final writer = ReaderProgressWriter((cfi, _) async {
        if (fail) throw StateError('disk full');
        positions.add(cfi);
      }, onError: errors.add);
      writer.update('saved', .5);
      await expectLater(writer.flush(), throwsStateError);
      expect(errors, hasLength(1));
      fail = false;
      await writer.flush();
      expect(positions, ['saved']);
      writer.dispose();
    },
  );
  testWidgets('invalid progress is ignored and disposal cancels the timer', (
    tester,
  ) async {
    final positions = <double>[];
    final writer = ReaderProgressWriter((_, fraction) async {
      positions.add(fraction);
    }, onError: (_) {});
    writer.update('invalid', double.nan);
    await writer.flush();
    expect(positions, isEmpty);
    writer.update('last', 1.5);
    writer.dispose();
    await tester.pump();
    expect(positions, [1.0]);
  });
}
