import 'dart:io';
import 'package:e_viewer_core/src/data/epub_metadata.dart';
import 'package:e_viewer_core/src/data/library_database.dart';
import 'package:e_viewer_core/src/data/library_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'library_fixture.dart';

void main() {
  late Directory temp;
  late LibraryDatabase db;
  late LibraryRepository repo;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('library_test_');
    db = LibraryDatabase(NativeDatabase.memory());
    repo = LibraryRepository(db, Directory('${temp.path}/library'));
  });
  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  test('EPUB metadata resolves OPF-relative cover and series', () async {
    final source = await epubFixture(temp);
    final metadata = readEpub(source.path);
    expect(metadata.title, 'A Book');
    expect(metadata.author, 'Writer');
    expect(metadata.series, 'Series One');
    expect(metadata.cover, isNotEmpty);
    expect(metadata.hash.length, 64);
  });
  test('missing metadata falls back to filename and no cover', () async {
    final source = await epubFixture(
      temp,
      name: 'Fallback.epub',
      hasTitle: false,
      cover: false,
    );
    final metadata = readEpub(source.path);
    expect(metadata.title, 'Fallback');
    expect(metadata.cover, isNull);
  });
  test(
    'invalid ZIP and unreadable spine are rejected without persistent files',
    () async {
      final invalid = await File(
        '${temp.path}/bad.epub',
      ).writeAsString('not a zip');
      await expectLater(repo.importBook(invalid), throwsA(anything));
      final noSpine = await epubFixture(temp, validSpine: false);
      await expectLater(
        repo.importBook(noSpine),
        throwsA(isA<FormatException>()),
      );
      expect(await db.select(db.localBooks).get(), isEmpty);
    },
  );
  test(
    'import copies private files, deduplicates by bytes and uses relative paths',
    () async {
      final source = await epubFixture(temp);
      final book = (await repo.importBook(source))!;
      expect(book.filePath, '${book.id}.epub');
      expect(
        await repo.file(book.filePath).readAsBytes(),
        await source.readAsBytes(),
      );
      expect(await repo.file(book.coverPath!).exists(), isTrue);
      final renamed = await source.copy('${temp.path}/another.epub');
      expect(await repo.importBook(renamed), isNull);
      expect(await db.select(db.localBooks).get(), hasLength(1));
    },
  );
  test(
    'editing preserves progress and supports multiple searchable collections',
    () async {
      final book = (await repo.importBook(await epubFixture(temp)))!;
      await repo.addCollection('History');
      await repo.addCollection('Favorites');
      final categories = await db.select(db.libraryCollections).get();
      await repo.saveProgress(book.id, 'epubcfi(/6/2)', .42);
      await repo.edit(
        book,
        title: 'Edited',
        author: 'Author B',
        series: 'Volume',
        collections: categories.map((c) => c.id).toSet(),
      );
      final books = await db.select(db.localBooks).get();
      final memberships = await db.select(db.libraryCollectionBooks).get();
      expect(books.single.progress, .42);
      expect(memberships, hasLength(2));
      for (final query in ['edited', 'author b', 'volume', 'history']) {
        expect(
          filterBooks(books, categories, memberships, query: query),
          hasLength(1),
        );
      }
      await repo.renameCollection(categories.first.id, 'Essays');
      final renamed = await db.select(db.libraryCollections).get();
      expect(
        filterBooks(books, renamed, memberships, query: 'Essays'),
        hasLength(1),
      );
      await repo.deleteCollection(categories.first.id);
      expect(await db.select(db.localBooks).get(), hasLength(1));
      expect(await db.select(db.libraryCollectionBooks).get(), hasLength(1));
    },
  );
  test(
    'book deletion removes files, memberships and series overrides only',
    () async {
      final book = (await repo.importBook(await epubFixture(temp)))!;
      await repo.addCollection('Keep');
      final category = (await db.select(db.libraryCollections).get()).single;
      await repo.edit(
        book,
        title: book.title,
        author: book.author,
        correction: SeriesOverride(
          bookId: book.id,
          name: 'Manual',
          author: book.author,
          volume: 1,
        ),
        collections: {category.id},
      );
      expect((await db.select(db.seriesOverrides).getSingle()).bookId, book.id);
      await repo.deleteBook(book);
      expect(await db.select(db.localBooks).get(), isEmpty);
      expect(await db.select(db.libraryCollectionBooks).get(), isEmpty);
      expect(await db.select(db.seriesOverrides).get(), isEmpty);
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
      expect(await db.select(db.libraryCollections).get(), hasLength(1));
      expect(await repo.directory.list().toList(), isEmpty);
    },
  );
  test('completion survives rereading and can be cleared manually', () async {
    final book = (await repo.importBook(await epubFixture(temp)))!;
    await repo.saveProgress(book.id, 'end', 1);
    await repo.saveProgress(book.id, 'start', .1);
    var current = (await db.select(db.localBooks).get()).single;
    expect(current.completedAt, isNotNull);
    expect(current.lastLocation, 'start');
    await repo.markCompleted(current, false);
    current = (await db.select(db.localBooks).get()).single;
    expect(current.completedAt, isNull);
  });
  test(
    'reconcile removes missing rows, owned orphan files and temporary files only',
    () async {
      final book = (await repo.importBook(await epubFixture(temp)))!;
      await repo.file(book.filePath).delete();
      final id = List.filled(64, 'a').join();
      await repo.file('$id.epub.tmp').writeAsString('interrupted');
      await repo.file('user-note.txt').writeAsString('keep');
      await repo.reconcile();
      expect(await db.select(db.localBooks).get(), isEmpty);
      expect(
        await repo.directory
            .list()
            .map((e) => e.uri.pathSegments.last)
            .toList(),
        ['user-note.txt'],
      );
    },
  );
  test('file resolution rejects traversal and absolute paths', () {
    expect(() => repo.file('../outside'), throwsFormatException);
    expect(() => repo.file(temp.path), throwsFormatException);
  });
  test('preferences persist on conflict update', () async {
    await repo.savePreference('reader', 'old');
    await repo.savePreference('reader', 'new');
    expect(await repo.preference('reader'), 'new');
  });
  test(
    'filters combine status, collection, query and deterministic sort',
    () async {
      final a = (await repo.importBook(
        await epubFixture(temp, name: 'a.epub', title: 'Alpha'),
      ))!;
      final z = (await repo.importBook(
        await epubFixture(temp, name: 'z.epub', title: 'Zeta'),
      ))!;
      await repo.saveProgress(z.id, 'cfi', .6);
      final books = await db.select(db.localBooks).get();
      expect(
        filterBooks(books, [], [], sort: LibrarySort.title).map((b) => b.title),
        ['Alpha', 'Zeta'],
      );
      expect(
        filterBooks(books, [], [], sort: LibrarySort.progress).first.id,
        z.id,
      );
      expect(
        filterBooks(books, [], [], filter: ReadingFilter.unread).single.id,
        a.id,
      );
      expect(
        filterBooks(books, [], [], filter: ReadingFilter.reading).single.id,
        z.id,
      );
      expect(filterBooks(books, [], [], collection: 123), isEmpty);
      expect(
        filterBooks(books, [], [], filter: ReadingFilter.completed),
        isEmpty,
      );
    },
  );
  test(
    'database survives closing and reopening separately from the main database',
    () async {
      final file = File('${temp.path}/independent.sqlite');
      final diskDb = LibraryDatabase(NativeDatabase(file));
      final diskRepo = LibraryRepository(diskDb, repo.directory);
      final book = (await diskRepo.importBook(await epubFixture(temp)))!;
      await diskRepo.saveProgress(book.id, 'saved-cfi', .25);
      await diskDb.close();
      final reopened = LibraryDatabase(NativeDatabase(file));
      expect(
        (await reopened.select(reopened.localBooks).get()).single.lastLocation,
        'saved-cfi',
      );
      await reopened.close();
    },
  );
}
