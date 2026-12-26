import 'dart:io';
import 'package:e_viewer_core/src/data/library_database.dart';
import 'package:e_viewer_core/src/data/library_repository.dart';
import 'package:e_viewer_core/src/library_model.dart';
import 'package:e_viewer_core/src/reader_diagnostics.dart';
import 'package:e_viewer_core/src/screens/library_shelf.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

// UI confirmation is tested at the repository boundary. Actual file/row deletion
// and cascading memberships are covered by library_repository_test.dart.
class _ShelfRepository extends LibraryRepository {
  _ShelfRepository(super.database, super.directory);
  void Function(LocalBook book)? onDelete;
  LocalBook? deleted;
  @override
  Future<void> deleteBook(LocalBook book) async {
    deleted = book;
    onDelete?.call(book);
  }
}

void main() {
  late Directory temp;
  late LibraryDatabase db;
  late LibraryModel model;
  late _ShelfRepository repository;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('shelf_test_');
    db = LibraryDatabase(NativeDatabase.memory());
    repository = _ShelfRepository(db, temp);
    model = LibraryModel(repository);
    repository.onDelete = (book) => model.change(() {
      model.books = model.books.where((b) => b.id != book.id).toList();
    });
    for (final title in ['Alpha', 'Beta']) {
      await File('${temp.path}/$title.epub').writeAsString('fixture');
      await db
          .into(db.localBooks)
          .insert(
            LocalBooksCompanion.insert(
              id: title,
              title: title,
              author: Value('$title Author'),
              filePath: '$title.epub',
              contentHash: title,
              byteSize: 7,
              importedAt: DateTime(2026),
            ),
          );
    }
    await model.repository.addCollection('Essays');
    await db
        .into(db.libraryCollectionBooks)
        .insert(
          LibraryCollectionBooksCompanion.insert(
            bookId: 'Alpha',
            collectionId: 1,
          ),
        );
    await model.initialize();
  });
  tearDown(() async {
    model.dispose();
    await db.close();
    await temp.delete(recursive: true);
  });
  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider.value(
          value: model,
          child: const LibraryShelf(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('diagnostic entry is gated, optional and consumed once', (
    tester,
  ) async {
    await pump(tester);
    final launcher = find.byTooltip('Record next reading');
    if (!readerDiagnostics) {
      expect(launcher, findsNothing);
      return;
    }
    expect(model.consumeTrace(), isNull);
    await tester.tap(launcher);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jump with contents'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Cancel recording'), findsOneWidget);
    expect(model.consumeTrace(), TraceScenario.contents);
    expect(model.consumeTrace(), isNull);
    await tester.pumpAndSettle();
    await tester.tap(launcher);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scroll across chapters'));
    await tester.pumpAndSettle();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(model.consumeTrace(), isNull);
  });

  testWidgets('shelf has no exit button and blocks back only during import', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byType(BackButton), findsNothing);
    expect(await tester.binding.handlePopRoute(), isFalse);
    model.change(() => model.busy = true);
    await tester.pump();
    expect(await tester.binding.handlePopRoute(), isTrue);
    expect(find.text('Alpha'), findsOneWidget);
  });

  testWidgets(
    'shelf searches author and collection names and reports no matches',
    (tester) async {
      await pump(tester);
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Beta Author');
      await tester.pumpAndSettle();
      expect(find.text('Alpha'), findsNothing);
      expect(find.text('Beta'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Essays');
      await tester.pumpAndSettle();
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Beta'), findsNothing);
      await tester.enterText(find.byType(TextField), 'missing');
      await tester.pumpAndSettle();
      expect(find.text('No matching books'), findsOneWidget);
    },
  );
  testWidgets('collection filter and list view show the selected books', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Essays'));
    await tester.pumpAndSettle();
    expect(find.text('Beta'), findsNothing);
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Change view'));
      await model.repository.preference('grid');
    });
    await tester.pumpAndSettle();
    expect(find.byType(SliverGrid), findsNothing);
    expect(find.text('Alpha'), findsOneWidget);
    expect(model.grid, isFalse);
  });
  testWidgets('reading status filter excludes unread books', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(DropdownButton<ReadingFilter>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completed').last);
    await tester.pumpAndSettle();
    expect(find.text('No matching books'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);
  });
  testWidgets(
    'book editor validates the title and persists metadata and multiple collections',
    (tester) async {
      await pump(tester);
      await tester.longPress(find.text('Alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit details & collections'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '');
      await tester.runAsync(() async {
        await tester.tap(find.text('Save'));
      });
      await tester.pumpAndSettle();
      expect(find.textContaining('Title is required'), findsOneWidget);
      await tester.enterText(fields.at(0), 'New title');
      await tester.enterText(fields.at(1), 'New author');
      await tester.runAsync(() async {
        await tester.tap(find.text('Save'));
        await db
            .select(db.localBooks)
            .watch()
            .firstWhere((rows) => rows.any((b) => b.title == 'New title'));
      });
      await tester.pumpAndSettle();
      expect(find.text('New title'), findsOneWidget);
      expect(find.text('Alpha'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('deleting requires confirmation before removing a book', (
    tester,
  ) async {
    await pump(tester);
    await tester.longPress(find.text('Beta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete book'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.deleted, isNull);
    expect(find.text('Beta'), findsOneWidget);
    await tester.longPress(find.text('Beta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete book'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    expect(repository.deleted?.id, 'Beta');
    expect(find.text('Beta'), findsNothing);
  });
}
