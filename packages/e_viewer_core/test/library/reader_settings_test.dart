import 'package:e_viewer_core/src/reader_preferences.dart';
import 'package:e_viewer_core/src/screens/reader_settings_sheet.dart';
import 'package:e_viewer_core/src/screens/reader_style_controls.dart';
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

  setUp(() {
    initial = ReaderPreferences();
    previews = [];
    writes = [];
    results = [];
  });

  Future<void> open(
    WidgetTester tester, {
    bool chinese = false,
    bool fixed = false,
    bool failOnce = false,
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
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              child: const Text('Open'),
              onPressed: () async {
                final result = await showModalBottomSheet<ReaderPreferences>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  enableDrag: false,
                  builder: (context) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: ReaderSettingsSheet(
                      current: initial,
                      fixedLayout: fixed,
                      onPreview: previews.add,
                      onSave: (p) async {
                        if (failOnce) {
                          failOnce = false;
                          throw StateError('test');
                        }
                        writes.add(p);
                      },
                    ),
                  ),
                );
                results.add(result);
              },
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
    expect(previews.single.style[Measure.fontSize], 110);
    await tap(tester, find.text('Forest').first);
    expect(find.text('100%'), findsOneWidget);
    await tap(tester, find.text('Original').first);
    expect(find.text('110%'), findsOneWidget);
    await tap(tester, find.text('Cancel'));
    expect(results, [null]);
    expect(writes, isEmpty);
    expect(initial.style[Measure.fontSize], 100);
  });

  testWidgets('narrow Chinese panel, real controls, back and explicit save', (
    tester,
  ) async {
    await open(tester, chinese: true, scale: 1.5);
    expect(find.text('完成').hitTestable(), findsOneWidget);
    await tap(tester, find.text('行距與段落'));
    expect(find.byType(ReadingSample), findsOneWidget);
    await tap(tester, find.text('依原書 → 0'));
    expect(previews.last.style[Measure.paragraphSpacing], 0);
    await tap(tester, find.byTooltip('重置段落距離'));
    expect(previews.last.style[Measure.paragraphSpacing], isNull);
    await tap(tester, find.byKey(const ValueKey(Measure.paragraphSpacing)));
    expect(previews.last.style[Measure.paragraphSpacing], 1);
    expect(previews.last.style[Measure.lineHeight], 1.6);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(results, isEmpty);
    expect(writes, isEmpty);
    await tap(tester, find.text('字元間距與縮排'));
    await tap(tester, find.byKey(const ValueKey(Measure.letterSpacing)));
    expect(previews.last.style[Measure.letterSpacing], 0.15);
    expect(find.text('完成').hitTestable(), findsOneWidget);
    await tap(tester, find.text('完成'));
    expect(writes.single.style[Measure.letterSpacing], 0.15);
    expect(results.single!.style[Measure.paragraphSpacing], 1);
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

  testWidgets('landscape custom colors and drag dismissal discard edits', (
    tester,
  ) async {
    await open(tester, size: const Size(740, 340), fixed: true);
    expect(find.textContaining('Fixed layout'), findsOneWidget);
    await tap(tester, find.text('Text & paper colors'));
    await tap(tester, find.byType(Slider).first);
    expect(previews.last.activeTheme, ReaderTheme.custom);
    expect(previews.last.style.foreground, isNot(initial.style.foreground));
    await tester.drag(find.text('Text & paper colors'), const Offset(0, 110));
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    expect(results, [null]);
  });

  testWidgets('system back discards all theme edits', (tester) async {
    await open(tester);
    await tap(tester, find.text('Font & weight'));
    await tap(tester, find.text('Serif'));
    await tap(tester, find.text('Bold text'));
    expect(previews.last.style.bold, isTrue);
    expect(previews.last.style.font, ReaderFont.serif);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    expect(results, [null]);
  });
}
