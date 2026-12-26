import 'dart:convert';

import 'package:e_viewer_core/src/reader_diagnostics.dart';
import 'package:e_viewer_core/src/screens/reader_diagnostic_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, Object?> valid() => {
    'type': 'readerTrace',
    'elapsed': 120,
    'dropped': 2,
    'opening': [
      [0, 'resume', 'unknown', 0, 9, 0, 0, 0],
    ],
    'rows': [
      [50, 'write', 'held', 1, -1, 2, 3456, 0],
      [65, 'read1', 'released', 1, 9, 2, 3456, 0],
    ],
  };

  test('summary accepts only bounded numeric rows and fixed codes', () {
    final data = valid();
    final report = ReaderTraceReport.parse(data, 200)!;
    expect(report.writes, 1);
    expect(ReaderTraceReport.parse({...data, 'url': 'private'}, 200), isNull);
    expect(ReaderTraceReport.parse(data, 65537), isNull);
    expect(ReaderTraceReport.parse({...data, 'elapsed': 60001}, 200), isNull);
    expect(
      ReaderTraceReport.parse({
        ...data,
        'rows': List.filled(513, (data['rows'] as List).first),
      }, 200),
      isNull,
    );
    expect(ReaderTraceReport.parse({...data, 'opening': []}, 200), isNull);
    for (final bad in [
      [10, 'epubcfi(private)', 'held', 1, -1, 2, 0, 0],
      [10, 'write', 'filename', 1, -1, 2, 0, 0],
      [10, 'write', 'held', 1, 17, 2, 0, 0],
      [10, 'write', 'held', 1, 1, 2, 0, 'secret'],
      [10, 'write', 'held', 1, 1, 2, 0, 0, 1],
      [10, 'write', 'held', 1, 1, 2, double.nan, 0],
      [121, 'write', 'held', 1, 1, 2, 0, 0],
    ]) {
      expect(
        ReaderTraceReport.parse({
          ...data,
          'rows': [bad],
        }, 200),
        isNull,
      );
    }
  });

  testWidgets(
    'narrow review is explicit, copies sanitized output and clears on lifecycle loss',
    (tester) async {
      tester.view.physicalSize = const Size(340, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = ValueNotifier(ReaderTraceReport.parse(valid(), 200));
      addTearDown(state.dispose);
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add(call.arguments['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TraceReview(
              scenario: TraceScenario.contents,
              report: state,
              clear: () => state.value = null,
            ),
          ),
        ),
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.tap(find.text('Jumped'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Released'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Released'));
      await tester.pumpAndSettle();
      expect(copied, isEmpty);
      await tester.tap(find.text('Copy summary'));
      await tester.pumpAndSettle();
      final result = jsonDecode(copied.single);
      expect(result['result'], 'jumped');
      expect(result['contact'], 'released');
      expect(result['planned'], 'contents');
      expect(result['opening'][0][1], 'resume');
      expect(result['truncated'], true);
      state.value = null;
      await tester.pumpAndSettle();
      expect(find.text('Recording cleared'), findsOneWidget);
      expect(find.text('Copy summary'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
