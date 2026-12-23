import 'dart:async';

import 'package:e_viewer_core/src/reader_preferences.dart';
import 'package:e_viewer_core/src/screens/reader_settings_sheet.dart';
import 'package:flutter/cupertino.dart'
    show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _zhTW = Locale('zh', 'TW');

// The core tests have no flutter_localizations dependency. Keep the app's
// Chinese strings on every route, using SDK defaults for framework controls.
class _TestLocaleFallback<T> extends LocalizationsDelegate<T> {
  const _TestLocaleFallback(this.delegate);

  final LocalizationsDelegate<T> delegate;

  @override
  bool isSupported(Locale locale) => locale == _zhTW;

  @override
  Future<T> load(Locale locale) => delegate.load(const Locale('en', 'US'));

  @override
  bool shouldReload(_TestLocaleFallback<T> old) => old.delegate != delegate;
}

void main() {
  late ReaderPreferences initial;
  late List<ReaderPreferences> previews, writes;
  late List<ReaderPreferences?> results;
  var backgroundTaps = 0;

  setUp(() {
    initial = ReaderPreferences();
    previews = [];
    writes = [];
    results = [];
    backgroundTaps = 0;
  });

  Future<void> open(
    WidgetTester tester, {
    bool chinese = false,
    bool fixed = false,
    bool failOnce = false,
    Future<void>? saveGate,
    double scale = 1,
    Size size = const Size(340, 740),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        locale: chinese ? _zhTW : const Locale('en'),
        supportedLocales: const [Locale('en'), _zhTW],
        localizationsDelegates: const [
          _TestLocaleFallback<MaterialLocalizations>(
            DefaultMaterialLocalizations.delegate,
          ),
          _TestLocaleFallback<CupertinoLocalizations>(
            DefaultCupertinoLocalizations.delegate,
          ),
        ],
        theme: chinese ? ThemeData.dark() : ThemeData.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => backgroundTaps++,
            child: SizedBox.expand(
              child: Center(
                child: Builder(
                  builder: (context) => TextButton(
                    child: const Text('Open'),
                    onPressed: () async {
                      final result = await showReaderSettings(
                        context: context,
                        current: initial,
                        fixedLayout: fixed,
                        onPreview: previews.add,
                        onSave: (p) async {
                          if (failOnce) {
                            failOnce = false;
                            throw StateError('test');
                          }
                          if (saveGate != null) await saveGate;
                          writes.add(p);
                        },
                      );
                      results.add(result);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('theme drafts, merged previews and cancel never write', (
    tester,
  ) async {
    await open(tester);
    final plus = find.text('A+');
    await tester.tap(plus);
    await tester.pump();
    await tester.tap(plus);
    await tester.pump(const Duration(milliseconds: 80));
    expect(previews, isEmpty);
    await tester.pump(const Duration(milliseconds: 100));
    expect(previews.single.typography[Measure.fontSize], 110);
    await tap(tester, find.text('Forest').first);
    expect(find.text('110%'), findsOneWidget);
    expect(previews.last.activeTheme, ReaderTheme.forest);
    expect(previews.last.typography[Measure.fontSize], 110);
    await tap(tester, find.text('Original').first);
    expect(find.text('110%'), findsOneWidget);
    await tap(tester, find.text('Cancel'));
    expect(results, [null]);
    expect(writes, isEmpty);
    expect(initial.typography[Measure.fontSize], 100);
  });

  testWidgets('narrow Chinese panel, real controls, back and explicit save', (
    tester,
  ) async {
    await open(tester, chinese: true, scale: 1.5);
    expect(find.text('完成').hitTestable(), findsOneWidget);
    await tap(tester, find.text('行距與段落'));
    expect(find.textContaining('範例文字'), findsNothing);
    expect(find.textContaining('渡輪'), findsNothing);
    await tap(tester, find.text('依原書 → 0'));
    expect(previews.last.typography[Measure.paragraphSpacing], 0);
    await tap(tester, find.byTooltip('重置段落距離'));
    expect(previews.last.typography[Measure.paragraphSpacing], isNull);
    await tap(tester, find.byKey(const ValueKey(Measure.paragraphSpacing)));
    expect(previews.last.typography[Measure.paragraphSpacing], 1);
    expect(previews.last.typography[Measure.lineHeight], 1.6);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(results, isEmpty);
    expect(writes, isEmpty);
    await tap(tester, find.text('字元間距與縮排'));
    await tap(tester, find.byKey(const ValueKey(Measure.letterSpacing)));
    expect(previews.last.typography[Measure.letterSpacing], 0.15);
    expect(find.text('完成').hitTestable(), findsOneWidget);
    await tap(tester, find.text('完成'));
    expect(writes.single.typography[Measure.letterSpacing], 0.15);
    expect(results.single!.typography[Measure.paragraphSpacing], 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed save leaves editable draft for retry', (tester) async {
    await open(tester, failOnce: true);
    await tap(tester, find.text('Paper').first);
    await tap(tester, find.text('Done'));
    expect(find.text('Could not save. Retry or cancel.'), findsOneWidget);
    expect(writes, isEmpty);
    expect(results, isEmpty);
    await tap(tester, find.text('Retry'));
    expect(writes.single.activeTheme, ReaderTheme.sepia);
    expect(results.single!.activeTheme, ReaderTheme.sepia);
    expect(initial.activeTheme, ReaderTheme.light);
  });

  testWidgets(
    'landscape custom colors survive shrinking and cancel discards edits',
    (tester) async {
      await open(tester, size: const Size(740, 340), fixed: true);
      expect(find.textContaining('Fixed layout'), findsOneWidget);
      await tap(tester, find.byTooltip('Expand settings'));
      await tap(tester, find.text('Text & paper colors'));
      await tap(tester, find.byType(Slider).first);
      expect(previews.last.activeTheme, ReaderTheme.custom);
      expect(previews.last.colors.foreground, isNot(initial.colors.foreground));
      await tester.drag(find.text('Text & paper colors'), const Offset(0, 110));
      await tester.pumpAndSettle();
      expect(results, isEmpty);
      expect(find.byTooltip('Expand settings'), findsOneWidget);
      await tap(tester, find.byType(BackButton));
      expect(find.text('Reset custom colors'), findsOneWidget);
      await tap(tester, find.text('Cancel'));
      expect(writes, isEmpty);
      expect(results, [null]);
    },
  );

  testWidgets('system back discards all theme edits', (tester) async {
    await open(tester);
    await tap(tester, find.text('Font & weight'));
    await tap(tester, find.text('Serif'));
    await tap(tester, find.text('Bold text'));
    expect(previews.last.typography.bold, isTrue);
    expect(previews.last.typography.font, ReaderFont.serif);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    expect(results, [null]);
  });

  testWidgets('two snap points keep the book size and isolate input', (
    tester,
  ) async {
    await open(tester);
    final panel = find.byKey(const ValueKey('reader-settings-panel'));
    double height() => tester.getSize(panel).height;
    expect(height(), closeTo(740 * 0.35, 1));
    expect(find.text('Reset custom colors'), findsNothing);
    final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
    expect(sheet.backgroundColor, Colors.transparent);
    expect(sheet.enableDrag, isFalse);
    await tap(tester, find.text('A+'));
    await tester.drag(find.text('Reading settings'), const Offset(0, -210));
    await tester.pumpAndSettle();
    expect(height(), closeTo(740 * 0.70, 1));
    await tap(tester, find.text('Page margins'));
    final slider = find.byKey(const ValueKey(Measure.marginInline));
    await tester.drag(slider, const Offset(60, 10));
    await tester.pumpAndSettle();
    final margin = previews.last.typography[Measure.marginInline];
    expect(margin, greaterThan(6));
    expect(height(), closeTo(740 * 0.70, 1));
    await tester.tapAt(const Offset(90, 90));
    await tester.pumpAndSettle();
    expect(backgroundTaps, 0);
    expect(height(), closeTo(740 * 0.35, 1));
    expect(results, isEmpty);
    expect(writes, isEmpty);
    await tester.tapAt(const Offset(90, 90));
    await tester.pumpAndSettle();
    expect(results, isEmpty);
    await tester.binding.setSurfaceSize(const Size(740, 340));
    await tester.pumpAndSettle();
    expect(height(), lessThan(340));
    expect(find.text('Done').hitTestable(), findsOneWidget);
    await tap(tester, find.text('Done'));
    expect(writes.single.typography[Measure.marginInline], margin);
    expect(writes.single.typography[Measure.fontSize], 105);
  });

  final old = ReaderPreferences.decode(
    '{"activeTheme":"sepia","themes":{"sepia":{"fontSize":125},"night":{"fontSize":90}}}',
  );

  testWidgets('unchanged Done does not migrate, prompt, or save', (
    tester,
  ) async {
    initial = old;
    await open(tester);
    await tap(tester, find.text('Done'));
    expect(writes, isEmpty);
    expect(previews, isEmpty);
    expect(results, [null]);
    expect(initial.needsMerge, isTrue);
  });

  testWidgets(
    'merge names the original card, can go back, and saves only once',
    (tester) async {
      initial = old;
      await open(tester);
      await tap(tester, find.text('Midnight'));
      expect(previews.last.typography[Measure.fontSize], 125);
      await tap(tester, find.text('Done'));
      expect(find.textContaining('“Paper”'), findsOneWidget);
      await tap(tester, find.text('Keep editing'));
      expect(writes, isEmpty);
      expect(results, isEmpty);
      await tap(tester, find.text('A+'));
      await tap(tester, find.text('Done'));
      await tap(tester, find.text('Merge & save'));
      expect(writes.single.activeTheme, ReaderTheme.night);
      expect(writes.single.typography[Measure.fontSize], 130);
      expect(results.single!.needsMerge, isFalse);
      expect(initial.needsMerge, isTrue);
    },
  );

  testWidgets(
    'immediate completion takes the last draft, not a pending preview',
    (tester) async {
      await open(tester);
      await tester.tap(find.text('A+'));
      await tester.pump();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(writes.single.typography[Measure.fontSize], 105);
      expect(previews, isEmpty);
    },
  );

  testWidgets('return before the debounce cancels the pending preview', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('A+'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(previews, isEmpty);
    expect(results, [null]);
    expect(writes, isEmpty);
  });

  testWidgets('save lock survives repeated taps, gestures and platform back', (
    tester,
  ) async {
    final pending = Completer<void>();
    await open(tester, saveGate: pending.future);
    await tap(tester, find.text('Paper'));
    await tester.tap(find.text('Done'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.text('Done')));
    await tester.tapAt(const Offset(60, 60));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 250));
    expect(results, isEmpty);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    pending.complete();
    await tester.pumpAndSettle();
    expect(writes.single.activeTheme, ReaderTheme.sepia);
    expect(results.single!.activeTheme, ReaderTheme.sepia);
  });
}
