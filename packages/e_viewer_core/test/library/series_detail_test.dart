import 'dart:io';

import 'package:drift/native.dart';
import 'package:e_viewer_core/src/data/library_database.dart';
import 'package:e_viewer_core/src/data/library_repository.dart';
import 'package:e_viewer_core/src/library_model.dart';
import 'package:e_viewer_core/src/screens/series_detail.dart';
import 'package:e_viewer_core/src/series/series_index.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory temp;
  late LibraryDatabase db;
  late LibraryModel model;
  late SeriesKey series;
  late List<String> opened;
  late List<String> managed;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('series_detail_');
    db = LibraryDatabase(NativeDatabase.memory());
    model = LibraryModel(LibraryRepository(db, temp));
    series = SeriesKey('Harbor Stories', 'Series writer');
    opened = [];
    managed = [];
  });

  tearDown(() async {
    model.dispose();
    await db.close();
    await temp.delete(recursive: true);
  });

  LocalBook book(
    String id,
    Volume volume, {
    int? read,
    bool done = false,
    String? cover,
  }) {
    model.overrides[id] = series.assign(id, position: volume);
    return LocalBook(
      id: id,
      title: 'Original $id',
      author: 'Book writer',
      series: '',
      filePath: '$id.epub',
      contentHash: id,
      byteSize: 1,
      importedAt: DateTime(2026),
      coverPath: cover,
      lastReadAt: read == null ? null : DateTime(2026, 1, read),
      completedAt: done ? DateTime(2026, 2) : null,
      progress: read == null ? 0 : .6,
    );
  }

  Future<void> pump(
    WidgetTester tester, {
    bool chinese = false,
    double scale = 1,
    Size size = const Size(700, 790),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: chinese ? ThemeData.dark() : ThemeData.light(),
        home: Scaffold(
          body: Localizations(
            locale: Locale(chinese ? 'zh' : 'en'),
            delegates: const [DefaultWidgetsLocalizations.delegate],
            child: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(scale),
              ),
              child: SeriesDetail(
                series: series,
                model: model,
                members: model.volumes(series),
                onOpen: (b) => opened.add(b.id),
                onManage: (b) => managed.add(b.id),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'one header, ordered compact rows, correct progress and actions',
    (tester) async {
      model.books = [
        book('side', extra('Dawn〈上〉'), read: 1),
        book('nine', numbered(9, '09'), read: 2),
        book('one', numbered(1, '01'), read: 3, done: true),
      ];
      await pump(tester);
      expect(find.text(series.name), findsOneWidget);
      expect(find.text(series.author), findsOneWidget);
      expect(find.textContaining('Original'), findsNothing);
      expect(find.text('Book writer'), findsNothing);
      expect(find.textContaining('3 books'), findsOneWidget);
      expect(find.text('Main volumes'), findsOneWidget);
      expect(find.text('Extras'), findsOneWidget);
      expect(find.text('Unnumbered'), findsNothing);
      // The resume button uses the same glyph as the missing cover.
      final cover = find.byWidgetPredicate(
        (widget) => widget is SizedBox && widget.child is ExcludeSemantics,
        description: 'series cover frame',
      );
      expect(
        find.descendant(
          of: cover,
          matching: find.byIcon(Icons.menu_book_outlined),
        ),
        findsOneWidget,
      );
      final labels = ['Vol. 01', 'Vol. 09', 'Dawn〈上〉'];
      final offsets = labels
          .map((l) => tester.getTopLeft(find.text(l)).dy)
          .toList();
      expect(offsets, orderedEquals(offsets.toList()..sort()));
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('60%'), findsNWidgets(2));
      expect(
        tester
            .widgetList<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .map((v) => v.value),
        [.6, .6],
      );
      await tester.tap(find.text('Continue reading · Vol. 09'));
      await tester.tap(find.text('Vol. 01'));
      await tester.longPress(find.text('Dawn〈上〉'));
      await tester.tap(find.byTooltip('Manage book').at(1));
      expect(opened, ['nine', 'one']);
      expect(managed, ['side', 'nine']);
    },
  );

  testWidgets(
    'filtered views keep totals, cover and continuation scope separate',
    (tester) async {
      model.books = [
        book('nine', numbered(9), read: 3, cover: 'nine.png'),
        book('one', numbered(1), read: 1, cover: 'one.png'),
      ];
      model.query = 'Original one';
      await pump(tester);
      expect(find.text('1 of 2 match'), findsOneWidget);
      expect(find.textContaining('2 books'), findsOneWidget);
      expect(find.text('Vol. 9'), findsNothing);
      expect(find.byType(Image), findsOneWidget);
      String cover() {
        final resized =
            tester.widget<Image>(find.byType(Image)).image as ResizeImage;
        return (resized.imageProvider as FileImage).file.path;
      }

      expect(cover(), endsWith('one.png'));
      await tester.tap(find.text('Continue reading · Vol. 1'));
      await tester.tap(find.text('View entire series'));
      await tester.pumpAndSettle();
      expect(cover(), endsWith('one.png'));
      await tester.tap(find.text('Continue reading · Vol. 9'));
      await tester.tap(find.text('Show matches'));
      await tester.pumpAndSettle();
      expect(opened, ['one', 'nine']);
      expect(model.query, 'Original one');
      expect(find.text('Vol. 9'), findsNothing);
    },
  );

  testWidgets('duplicate and unnumbered rows remain distinguishable', (
    tester,
  ) async {
    model.books = [
      book('stray', unnumbered),
      book('first', numbered(1)),
      book('second', numbered(1)),
    ];
    await pump(tester);
    expect(find.text('Duplicate'), findsNWidgets(2));
    expect(find.text('Unnumbered'), findsOneWidget);
    expect(find.text('Original first'), findsOneWidget);
    expect(find.text('Original second'), findsOneWidget);
    expect(find.text('Original stray'), findsOneWidget);
    expect(find.textContaining('Continue reading'), findsNothing);
    await tester.tap(find.text('Original second'));
    expect(opened, ['second']);
  });

  testWidgets('long names and percentages fit at 340 with large Chinese text', (
    tester,
  ) async {
    series = SeriesKey('海港紀事：夜航與黎明的故事', '');
    const title = '特別篇｜夜色裡的燈塔與守望者〈下〉';
    model.books = [book('side', extra(title), read: 1)];
    await pump(tester, chinese: true, scale: 1.7, size: const Size(340, 840));
    expect(find.text('未知作者'), findsOneWidget);
    expect(find.textContaining('已收錄 1 本'), findsOneWidget);
    expect(find.text('正篇'), findsNothing);
    expect(find.text('番外'), findsOneWidget);
    await tester.scrollUntilVisible(find.text(title), 180);
    await tester.pumpAndSettle();
    expect(find.byTooltip('管理書籍'), findsOneWidget);
    expect(find.text('60%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'landscape uses a lazy list even when the outer shelf uses a grid',
    (tester) async {
      model.books = [for (var i = 26; i >= 1; i--) book('$i', numbered(i))];
      await pump(tester, size: const Size(880, 390));
      expect(find.textContaining('26 books'), findsOneWidget);
      expect(find.text('Vol. 26'), findsNothing);
      await tester.scrollUntilVisible(find.text('Vol. 26'), 240);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vol. 26'));
      expect(opened, ['26']);
      expect(model.grid, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
