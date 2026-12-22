import 'dart:io';
import 'package:drift/native.dart';
import 'package:e_viewer_core/src/data/library_database.dart';
import 'package:e_viewer_core/src/data/library_repository.dart';
import 'package:e_viewer_core/src/library_model.dart';
import 'package:e_viewer_core/src/screens/book_editor.dart';
import 'package:e_viewer_core/src/screens/import_review.dart';
import 'package:e_viewer_core/src/screens/library_shelf.dart';
import 'package:e_viewer_core/src/screens/series_picker.dart';
import 'package:e_viewer_core/src/series/import_plan.dart';
import 'package:e_viewer_core/src/series/series_index.dart';
import 'package:e_viewer_core/src/series/shelf_entries.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'library_fixture.dart';

void main() {
  late Directory temp;
  late LibraryDatabase db;
  late LibraryRepository repo;
  late LibraryModel model;
  late ImportPlan plan;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('series_ui_');
    db = LibraryDatabase(NativeDatabase.memory());
    repo = LibraryRepository(db, Directory('${temp.path}/library'));
    for (final i in [2, 1, 12]) {
      final f = await epubFixture(
        temp,
        title: 'Harbor 第$i集',
        series: '',
        cover: false,
      );
      await repo.importBook(f);
    }
    model = LibraryModel(repo);
    await model.initialize();
    final file = await epubFixture(
      temp,
      name: 'other.epub',
      title: 'Cloud 第1集',
      series: 'Cloud',
      cover: false,
    );
    plan = await ImportPlan.scan(
      [(name: 'other.epub', path: file.path)],
      model.books,
      model.overrides,
      origin: SeriesKey('Harbor', 'Writer'),
    );
  });
  tearDown(() async {
    model.dispose();
    await db.close();
    await temp.delete(recursive: true);
  });

  Future<void> pump(WidgetTester tester, {bool review = false}) async {
    await tester.binding.setSurfaceSize(const Size(340, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: model,
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: review
              ? Scaffold(
                  body: Builder(
                    builder: (context) => TextButton(
                      onPressed: () => Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ImportReview(plan: plan),
                        ),
                      ),
                      child: const Text('Review'),
                    ),
                  ),
                )
              : const LibraryShelf(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (review) {
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
    }
  }

  testWidgets(
    'series labels distinguish names and authors with large Chinese text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(340, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const name = 'North Star · 航海紀事，第十部';
      final a = SeriesKey(name, '甲　海, 乙');
      final b = SeriesKey(name, '');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Localizations(
              locale: const Locale('zh', 'TW'),
              delegates: const [DefaultWidgetsLocalizations.delegate],
              child: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.7)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SeriesTargetLabel(a),
                    SeriesTargetLabel(b, count: 2),
                    const SeriesTargetLabel(null),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text(name), findsNWidgets(2));
      expect(find.text('系列作者：甲　海, 乙'), findsOneWidget);
      expect(find.text('系列作者：未知作者 · 2 本'), findsOneWidget);
      expect(find.text('單行本'), findsOneWidget);
      expect(
        tester.getBottomLeft(find.text(name).first).dy,
        lessThan(tester.getTopLeft(find.text('系列作者：甲　海, 乙')).dy),
      );
      expect(
        tester.widget<Text>(find.text(name).first).semanticsLabel,
        '系列：$name',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'one tap selects the EPUB title when a manual target has two suggestions',
    (tester) async {
      await tester.runAsync(() async {
        final file = await epubFixture(
          temp,
          name: 'two.epub',
          title: 'North Star Moon',
          series: '',
          cover: false,
        );
        plan = await ImportPlan.scan(
          [(name: 'North Star Sun.epub', path: file.path)],
          [],
          {},
        );
        plan.choose(
          plan.groups.single,
          SeriesChoice.manual(SeriesKey('North Star Atlas', 'Writer')),
        );
      });
      await pump(tester, review: true);
      expect(plan.canImport, isFalse);
      expect(find.text('Confirm series'), findsNothing);
      expect(find.text('Filename: Sun'), findsOneWidget);
      final useTitle = find.text('EPUB title: Moon');
      await tester.ensureVisible(useTitle);
      await tester.pumpAndSettle();
      await tester.tap(useTitle);
      await tester.pumpAndSettle();
      expect(plan.canImport, isTrue);
      expect(plan.preview.books.values.single.position, extra('Moon'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'explicit unnumbered still offers a manual extra without applying it',
    (tester) async {
      final series = SeriesKey('Port 海風', 'A');
      final single = model.books.first.copyWith(title: 'Port 月光');
      model.books = [single];
      model.overrides = {
        single.id: series.assign(single.id, position: unnumbered),
      };
      await tester.pumpWidget(
        MaterialApp(
          home: BookEditor(book: single, model: model),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unnumbered'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Extra'));
      await tester.pumpAndSettle();
      expect(find.text('月光'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Unnumbered'), findsOneWidget);
      expect(overridePosition(model.overrides[single.id]), unnumbered);
    },
  );

  testWidgets('a lone manually assigned volume prefills only when adopted', (
    tester,
  ) async {
    final series = SeriesKey('North Star 航海紀事', 'A, B');
    const label = '-Arc- 燈塔〈上〉';
    final single = model.books.first.copyWith(
      title: 'North Star $label',
      author: 'A',
    );
    model.books = [single];
    model.overrides = {single.id: series.assign(single.id)};
    await tester.binding.setSurfaceSize(const Size(340, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: BookEditor(book: single, model: model),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('North Star 航海紀事'), findsOneWidget);
    expect(find.text('Series author: A, B'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    await tester.tap(find.text('Unnumbered'));
    await tester.pumpAndSettle();
    expect(find.text('Use extra: $label'), findsOneWidget);
    await tester.tap(find.text('Extra'));
    await tester.pumpAndSettle();
    expect(find.text(label), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Revised',
    );
    await tester.tap(find.text('Main'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Extra'));
    await tester.pumpAndSettle();
    expect(find.text('Revised'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Unnumbered'), findsOneWidget);
    expect(overridePosition(model.overrides[single.id]), isNull);
    await tester.enterText(
      find.byType(TextField).first,
      'Completely different',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unnumbered'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Use extra:'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'old split volume offers a complete editable title without writing on cancel',
    (tester) async {
      final series = SeriesKey('Harbor Stories', 'Writer');
      const top = '-arc- Dawn〈上〉', end = '-arc- Dawn〈下〉';
      final books = model.books;
      final first = books.first.copyWith(title: 'Harbor $top');
      final last = books.last.copyWith(title: 'Harbor $end');
      model.books = [first, last];
      model.overrides = {
        first.id: series.assign(first.id),
        last.id: series.assign(last.id, position: extra(end)),
      };
      await tester.binding.setSurfaceSize(const Size(340, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: BookEditor(book: first, model: model),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unnumbered'));
      await tester.pumpAndSettle();
      expect(find.text('Use extra: $top'), findsOneWidget);
      await tester.tap(find.text('Extra'));
      await tester.pumpAndSettle();
      expect(find.text(top), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'Changed',
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unnumbered'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use extra: $top'));
      await tester.pumpAndSettle();
      expect(find.text('Extra · $top'), findsOneWidget);
      expect(overridePosition(model.overrides[first.id]), isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'immediate apply validates the latest volume and preserves padding',
    (tester) async {
      await pump(tester, review: true);
      final edit = find.text('Edit volume');
      await tester.ensureVisible(edit);
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '0');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a positive integer'), findsOneWidget);
      expect(plan.items.single.edited, isNull);
      await tester.enterText(find.byType(TextField), '07');
      await tester.pump();
      await tester.enterText(find.byType(TextField), '０９');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(plan.items.single.edited, numbered(9, '09'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'mixed filename group can select one author and rename an extra',
    (tester) async {
      await tester.runAsync(() async {
        final files = <ImportSource>[];
        for (final n in ['01', '02', 'After']) {
          final file = await epubFixture(
            temp,
            name: 'part$n.epub',
            author: n == '02' ? 'B' : 'A',
            series: '',
            title: 'Test-$n',
            cover: false,
          );
          files.add((name: 'Voyage $n.epub', path: file.path));
        }
        plan = await ImportPlan.scan(files, model.books, model.overrides);
      });
      await pump(tester, review: true);
      expect(plan.canImport, isFalse);
      final confirm = find.text('Confirm series');
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      await tester.tap(find.text('A'));
      await tester.pumpAndSettle();
      expect(plan.canImport, isTrue);
      expect(plan.groups.single.detected, SeriesKey('Voyage', 'A'));
      final edit = find.text('Edit volume').last;
      await tester.ensureVisible(edit);
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('After'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Lighthouse');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(
        plan.preview.books[plan.items.last.id]!.position,
        extra('Lighthouse'),
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(model.books, hasLength(3));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('one book opens a series; only removing the last one exits', (
    tester,
  ) async {
    final first = model.books.singleWhere((b) => b.title == 'Harbor 第1集');
    final second = model.books.singleWhere((b) => b.title == 'Harbor 第2集');
    model.books = [first];
    await pump(tester);
    expect(find.text('1 book'), findsOneWidget);
    await tester.tap(find.text('Harbor'));
    await tester.pumpAndSettle();
    expect(find.text('Vol. 1'), findsOneWidget);
    expect(find.text(first.title), findsNothing);
    expect(find.byTooltip('Change view'), findsNothing);
    expect(find.byTooltip('Import EPUB'), findsOneWidget);
    model.change(() => model.books = [second, first]);
    await tester.pumpAndSettle();
    expect(find.textContaining('2 books'), findsOneWidget);
    expect(find.text('Vol. 2'), findsOneWidget);
    model.change(() => model.books = [first]);
    await tester.pumpAndSettle();
    expect(find.text('Vol. 1'), findsOneWidget);
    model.change(() => model.query = 'missing');
    await tester.pumpAndSettle();
    expect(find.text('0 of 1 match'), findsOneWidget);
    await tester.tap(find.text('View entire series'));
    await tester.pumpAndSettle();
    expect(find.text('Vol. 1'), findsOneWidget);
    model.change(() => model.books = []);
    await tester.pumpAndSettle();
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Harbor'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'an empty series waits for its editor to close before returning',
    (tester) async {
      final book = model.books.first;
      model.books = [book];
      await pump(tester);
      await tester.tap(find.text('Harbor'));
      await tester.pumpAndSettle();
      await tester.longPress(
        find.text('Vol. ${model.index.books[book.id]!.volume}'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit details & collections'));
      await tester.pumpAndSettle();
      model.change(() => model.books = []);
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Library'), findsOneWidget);
      expect(find.text('Harbor'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'review distinguishes a new title-based series from a later volume',
    (tester) async {
      Future<void> preview(String title) async {
        await tester.runAsync(() async {
          final file = await epubFixture(
            temp,
            name: 'review.epub',
            title: title,
            series: '',
            cover: false,
          );
          plan = await ImportPlan.scan(
            [(name: 'review.epub', path: file.path)],
            model.books,
            model.overrides,
          );
        });
      }

      await preview('海港紀事第一集');
      await pump(tester, review: true);
      expect(find.text('海港紀事'), findsOneWidget);
      expect(find.text('Series author: Writer'), findsOneWidget);
      expect(find.text('New series · Detected from title'), findsOneWidget);
      expect(find.text('Vol. 1 · Writer · From title'), findsOneWidget);
      expect(find.text('海港紀事第一集'), findsOneWidget);
      await tester.tap(find.text('海港紀事'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep standalone'));
      await tester.pumpAndSettle();
      expect(find.text('Standalone'), findsOneWidget);
      expect(find.textContaining('Series author:'), findsNothing);
      expect(find.text('New series · Detected from title'), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        expect(await db.select(db.localBooks).get(), hasLength(3));
        expect(await db.select(db.seriesOverrides).get(), isEmpty);
      });
      model.books = [model.books.singleWhere((b) => b.title == 'Harbor 第1集')];
      await preview('Harbor第二集');
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(find.text('Harbor'), findsOneWidget);
      expect(find.text('Series author: Writer'), findsOneWidget);
      expect(find.text('1 in library · 1 new'), findsOneWidget);
      expect(find.text('New series · Detected from title'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a single search hit retains series navigation and restores the shelf',
    (tester) async {
      await pump(tester);
      expect(find.text('Harbor'), findsOneWidget);
      expect(find.text('3 books'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '第12');
      await tester.pumpAndSettle();
      expect(find.text('1 of 3 match'), findsOneWidget);
      await tester.tap(find.text('Harbor'));
      await tester.pumpAndSettle();
      expect(find.text('Vol. 12'), findsOneWidget);
      expect(find.text('Harbor 第12集'), findsNothing);
      expect(find.text('1 of 3 match'), findsOneWidget);
      expect(find.byType(SliverGrid), findsNothing);
      expect(find.text('Vol. 1'), findsNothing);
      await tester.tap(find.text('View entire series'));
      await tester.pumpAndSettle();
      expect(find.text('Vol. 1'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Vol. 1')).dy,
        lessThan(tester.getTopLeft(find.text('Vol. 12')).dy),
      );
      await tester.tap(find.text('Show matches'));
      await tester.pumpAndSettle();
      expect(find.text('Vol. 1'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('第12'), findsOneWidget);
      expect(find.byType(SliverGrid), findsOneWidget);
      expect(find.text('1 of 3 match'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'target mismatch blocks import; creating a series then cancelling never writes',
    (tester) async {
      await pump(tester, review: true);
      final confirm = find.widgetWithText(
        FilledButton,
        'Confirm import (1 book)',
      );
      expect(confirm, findsNothing);
      expect(plan.canImport, isFalse);
      expect(find.text('Review now (1 group)'), findsOneWidget);
      expect(find.textContaining('Target mismatch'), findsOneWidget);
      await tester.tap(find.text('Harbor'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create series'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Harbor');
      await tester.pumpAndSettle();
      expect(find.textContaining('Check existing'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'New series');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use this name'));
      await tester.pumpAndSettle();
      expect(find.text('New series'), findsOneWidget);
      expect(find.text('Series author: Writer'), findsOneWidget);
      expect(find.text('New series · Detected from title'), findsNothing);
      expect(find.text('New series · 1 new'), findsOneWidget);
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Review'), findsOneWidget);
      await tester.runAsync(() async {
        expect(await db.select(db.seriesOverrides).get(), isEmpty);
        expect(await db.select(db.localBooks).get(), hasLength(3));
        expect(await repo.directory.list().toList(), hasLength(3));
      });
    },
  );

  testWidgets(
    'all titles and unclassified work in list view on a narrow screen',
    (tester) async {
      model.grid = false;
      await pump(tester);
      expect(find.textContaining('0 of 3 finished'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.text('All titles'));
        await repo.preference('shelfMode');
      });
      await tester.pumpAndSettle();
      expect(model.mode, ShelfMode.books);
      expect(find.text('Harbor 第2集'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.text('Collections'));
        await repo.preference('shelfMode');
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unclassified'));
      await tester.pumpAndSettle();
      expect(model.unclassified, isTrue);
      expect(find.text('Harbor'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'edit a volume, keep it standalone, then restore automatic grouping',
    (tester) async {
      await pump(tester);
      await tester.tap(find.text('Harbor'));
      await tester.pumpAndSettle();
      final book = model.books.firstWhere((b) => b.title == 'Harbor 第1集');
      Future<void> edit(String label) async {
        await tester.longPress(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit details & collections'));
        await tester.pumpAndSettle();
      }

      Future<void> save(bool hasRow) async {
        await tester.runAsync(() async {
          await tester.tap(find.text('Save'));
          await db
              .select(db.seriesOverrides)
              .watch()
              .firstWhere(
                (rows) => rows.any((r) => r.bookId == book.id) == hasRow,
              )
              .timeout(const Duration(seconds: 4));
        });
        await tester.pumpAndSettle();
      }

      await edit('Vol. 1');
      await tester.tap(find.text('Harbor'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep standalone'));
      await tester.pumpAndSettle();
      await save(true);
      expect(find.text('Vol. 1'), findsNothing);
      expect(find.text(book.title), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text(book.title), findsOneWidget);
      await edit(book.title);
      await tester.tap(find.text('Restore automatic detection'));
      await tester.pumpAndSettle();
      await save(false);
      expect(find.text(book.title), findsNothing);
      expect(model.entries.single.all, hasLength(3));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'large synthetic shelf supports landscape search and fast scrolling',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(870, 390));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final template = model.books.first;
      model.books = [
        for (var i = 0; i < 3000; i++)
          template.copyWith(
            id: '$i',
            title: 'Series ${i ~/ 10} 第${i % 10 + 1}集',
          ),
      ];
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: model,
          child: const MaterialApp(home: LibraryShelf()),
        ),
      );
      await tester.pumpAndSettle();
      expect(model.entries, hasLength(300));
      final initialIndex = model.index;
      await tester.enterText(find.byType(TextField), '第10集');
      await tester.pumpAndSettle();
      expect(
        model.entries.every((e) => e.matches.length == 1 && e.all.length == 10),
        isTrue,
      );
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, -950),
        3000,
      );
      await tester.pumpAndSettle();
      expect(model.index, same(initialIndex));
      expect(tester.takeException(), isNull);
    },
  );
}
