import 'dart:io';

import 'package:e_viewer_core/src/screens/import_review.dart';
import 'package:e_viewer_core/src/screens/series_picker.dart';
import 'package:e_viewer_core/src/series/import_plan.dart';
import 'package:e_viewer_core/src/series/series_index.dart';
import 'package:flutter/cupertino.dart'
    show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'library_fixture.dart';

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
  late Directory temp;
  setUp(() async => temp = await Directory.systemTemp.createTemp('review_'));
  tearDown(() async => temp.delete(recursive: true));

  Future<ImportSource> source(String title, {String? filename}) async {
    final file = await epubFixture(
      temp,
      name: '$title.epub',
      title: title,
      series: '',
      cover: false,
    );
    return (name: filename ?? 'book.epub', path: file.path);
  }

  Future<ImportPlan> scan(Iterable<ImportSource> files) =>
      ImportPlan.scan(files, [], {});

  test('membership, duplicate consent and regrouping share one gate', () async {
    final plan = await scan([
      await source('Jetty 第一集'),
      await source('Jetty 第1集'),
      await source('Jetty 第2集'),
    ]);
    final group = plan.groups.single;
    plan.changeMode(Detection.manual);
    expect(plan.pendingReviews.single.step, ReviewStep.series);
    expect(plan.conflicts(plan.groups.single), isTrue);
    expect(plan.canImport, isFalse);
    final series = SeriesChoice.manual(SeriesKey('Jetty', 'Writer'));
    plan.choose(plan.groups.single, series);
    expect(plan.pendingReviews.single.step, ReviewStep.duplicates);
    expect(plan.pendingReviews.single.groupId, group.identity);
    expect(plan.canImport, isFalse);
    plan.groups.single.keepConflicts = true;
    expect(plan.canImport, isTrue);
    final first = plan.items.first;
    plan.setPosition(first, numbered(2));
    expect(plan.pendingReviews.single.step, ReviewStep.duplicates);
    expect(plan.groups.single.keepConflicts, isFalse);
    plan.assign([first], const SeriesChoice.standalone());
    expect(plan.groups, hasLength(2));
    expect(plan.canImport, isTrue);
    plan.assign([first], series);
    expect(plan.groups, hasLength(1));
    expect(plan.canImport, isFalse);
    plan.omit(first, true);
    expect(plan.pendingReviews, isEmpty);
    expect(plan.canImport, isTrue);
    plan.omit(first, false);
    expect(plan.pendingReviews.single.groupId, group.identity);
    expect(plan.canImport, isFalse);
  });

  Future<void> open(
    WidgetTester tester,
    ImportPlan plan, {
    bool chinese = false,
    double scale = 1,
    Size size = const Size(340, 740),
    ValueChanged<bool?>? onClose,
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
              onPressed: () async {
                final result = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (context) => MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        textScaler: TextScaler.linear(scale),
                        padding: const EdgeInsets.only(bottom: 24),
                      ),
                      child: ImportReview(plan: plan),
                    ),
                  ),
                );
                onClose?.call(result);
              },
              child: const Text('Open review'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open review'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'lazy last row and two distant groups, then separate final confirmation',
    (tester) async {
      final plan = (await tester.runAsync(() async {
        final files = <ImportSource>[];
        for (var i = 0; i < 28; i++) {
          files.add(await source('Island $i letter'));
        }
        final batch = await scan(files);
        batch.changeMode(Detection.manual, group: batch.groups[1]);
        batch.changeMode(Detection.manual, group: batch.groups.last);
        return batch;
      }))!;
      expect(plan.groups, hasLength(28));
      final result = <bool?>[];
      await open(tester, plan, chinese: true, scale: 1.5, onClose: result.add);
      expect(find.text('還有 2 組需要確認'), findsOneWidget);
      expect(find.text('Island 27 letter'), findsNothing);
      await tap(tester, '前往確認（2 組）');

      Finder focusedSeries() => find.byWidgetPredicate(
        (w) => w is SeriesTargetButton && w.focusNode?.hasPrimaryFocus == true,
      );
      expect(focusedSeries().hitTestable(), findsOneWidget);
      await tester.tap(focusedSeries());
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(plan.pendingReviews, hasLength(2));
      await tester.tap(find.byType(SeriesTargetButton).hitTestable().first);
      await tester.pumpAndSettle();
      await tap(tester, '不加入系列（單行本）');
      expect(plan.pendingReviews, hasLength(1));
      expect(find.text('Island 27 letter'), findsNothing);
      await tap(tester, '下一個待確認（1 組）');
      expect(focusedSeries().hitTestable(), findsOneWidget);
      expect(find.text('Island 27 letter'), findsOneWidget);
      final action = tester.getRect(focusedSeries());
      expect(action.bottom, lessThan(tester.getTopLeft(find.text('取消')).dy));
      await tester.tap(focusedSeries());
      await tester.pumpAndSettle();
      await tap(tester, '不加入系列（單行本）');
      expect(plan.canImport, isTrue);
      expect(result, isEmpty);
      expect(find.text('Island 27 letter'), findsOneWidget);
      await tap(tester, '確認匯入（28 本）');
      expect(result, [true]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'collapsed group expands to each conflicting label, counted once',
    (tester) async {
      final plan = (await tester.runAsync(() async {
        final batch = await scan([
          await source('North Star Moon', filename: 'North Star Sun.epub'),
          await source('North Star Sea', filename: 'North Star Sky.epub'),
        ]);
        batch.assign(
          batch.items,
          SeriesChoice.manual(SeriesKey('North Star Atlas', 'Writer')),
        );
        return batch;
      }))!;
      expect(plan.pendingReviews.single.step, ReviewStep.extra);
      await open(tester, plan);
      expect(find.text('1 group to review'), findsOneWidget);
      final expand = find.text('Review 2 books');
      await tester.ensureVisible(expand);
      await tester.pumpAndSettle();
      await tap(tester, 'Review 2 books');
      expect(find.text('Filename: Sun'), findsNothing);
      await tap(tester, 'Review now (1 group)');
      final buttons = find.byWidgetPredicate(
        (w) => w is OutlinedButton && w.focusNode?.hasPrimaryFocus == true,
      );
      final first = plan.pendingReviews.single;
      expect(buttons.hitTestable(), findsOneWidget);
      await tester.tap(buttons);
      await tester.pumpAndSettle();
      expect(plan.pendingReviews.single.itemId, isNot(first.itemId));
      await tap(tester, 'Next review (1 group)');
      expect(buttons.hitTestable(), findsOneWidget);
      await tester.tap(buttons);
      await tester.pumpAndSettle();
      expect(plan.canImport, isTrue);
      expect(find.text('Confirm import (2 books)'), findsOneWidget);
      await tap(tester, 'Cancel');
      expect(find.text('Open review'), findsOneWidget);
    },
  );

  testWidgets('duplicate consent is never automatic and can be withdrawn', (
    tester,
  ) async {
    final plan = (await tester.runAsync(
      () async => scan([await source('Port 第1集'), await source('Port 第一集')]),
    ))!;
    await open(tester, plan, size: const Size(740, 340));
    expect(plan.pendingReviews.single.step, ReviewStep.duplicates);
    await tap(tester, 'Review now (1 group)');
    final tile = find.byType(CheckboxListTile);
    expect(tile.hitTestable(), findsOneWidget);
    expect(tester.widget<CheckboxListTile>(tile).focusNode?.hasFocus, isTrue);
    expect(plan.groups.single.keepConflicts, isFalse);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('Confirm import (2 books)'), findsOneWidget);
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(plan.canImport, isFalse);
    expect(find.text('Review now (1 group)'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Open review'), findsOneWidget);
  });

  testWidgets(
    'unreadable, skipped and recoverable books never become blockers',
    (tester) async {
      final plan = (await tester.runAsync(() async {
        final file = await source('Coast');
        return scan([file, file, (name: 'invalid.epub', path: null)]);
      }))!;
      final result = <bool?>[];
      await open(tester, plan, onClose: result.add);
      expect(
        find.text('3 selected · 1 new · 1 skipped · 1 unreadable'),
        findsOneWidget,
      );
      expect(find.text('Confirm import (1 book)'), findsOneWidget);
      await tester.tap(find.byTooltip('Book options'));
      await tester.pumpAndSettle();
      await tap(tester, 'Skip this book');
      expect(plan.canImport, isFalse);
      expect(find.text('No new books to import'), findsOneWidget);
      expect(find.text('Duplicates (skipped) · 1'), findsOneWidget);
      expect(find.text('Unreadable files · 1'), findsOneWidget);
      expect(find.textContaining('Review now'), findsNothing);
      expect(find.textContaining('Confirm import'), findsNothing);
      await tap(tester, 'Manually skipped · 1');
      await tester.tap(find.byTooltip('Restore'));
      await tester.pumpAndSettle();
      expect(plan.canImport, isTrue);
      expect(find.text('Confirm import (1 book)'), findsOneWidget);
      await tap(tester, 'Cancel');
      expect(result, [false]);
    },
  );

  testWidgets('no readable items offers a way back only', (tester) async {
    final plan = await scan([(name: 'invalid.epub', path: null)]);
    final result = <bool?>[];
    await open(tester, plan, onClose: result.add);
    expect(plan.pendingReviews, isEmpty);
    expect(plan.canImport, isFalse);
    expect(find.text('No new books to import'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    await tap(tester, 'Back');
    expect(result, [false]);
  });
}
