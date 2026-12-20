import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'epub_metadata.dart';
import 'library_database.dart';
import '../series/series_index.dart';

enum LibrarySort { recent, imported, title, author, progress }

enum ReadingFilter { all, unread, reading, completed }

class LibraryRepository {
  LibraryRepository(this.database, this.directory);
  final LibraryDatabase database;
  final Directory directory;

  File file(String relativePath) {
    final absolute = p.normalize(p.join(directory.path, relativePath));
    if (p.isAbsolute(relativePath) || !p.isWithin(directory.path, absolute)) {
      throw const FormatException('Invalid library path');
    }
    return File(absolute);
  }

  Future<LocalBook?> importBook(
    File source, {
    String? expectedHash,
    String? displayTitle,
    NameHint? filename,
    SeriesOverride? correction,
  }) async {
    final metadata = await compute(readEpub, source.path);
    if ((expectedHash != null && metadata.hash != expectedHash) ||
        (correction != null && correction.bookId != metadata.hash)) {
      throw const FormatException('File changed after preview');
    }
    final existing = await (database.select(
      database.localBooks,
    )..where((b) => b.contentHash.equals(metadata.hash))).getSingleOrNull();
    if (existing != null) return null;
    final id = metadata.hash;
    final bookPath = '$id.epub';
    final coverPath = metadata.cover == null
        ? null
        : '$id${metadata.coverExtension}';
    await directory.create(recursive: true);
    final staging = file('$id.epub.tmp');
    try {
      await source.copy(staging.path);
      await staging.rename(file(bookPath).path);
      if (coverPath != null) {
        final coverStaging = file('$coverPath.tmp');
        await coverStaging.writeAsBytes(metadata.cover!, flush: true);
        await coverStaging.rename(file(coverPath).path);
      }
      await database.transaction(() async {
        await database
            .into(database.localBooks)
            .insert(
              LocalBooksCompanion.insert(
                id: id,
                title: metadata.titleFromFile
                    ? displayTitle ?? metadata.title
                    : metadata.title,
                titleFromFile: Value(metadata.titleFromFile),
                seriesPosition: Value(metadata.position),
                filenameSeries: Value(filename?.prefix),
                filenameKind: Value(filename?.kind.name),
                filenameLabel: Value(filename?.value.label),
                author: Value(metadata.author),
                series: Value(metadata.series),
                filePath: bookPath,
                coverPath: Value(coverPath),
                contentHash: metadata.hash,
                byteSize: metadata.size,
                importedAt: DateTime.now(),
              ),
            );
        if (correction != null) {
          await database.into(database.seriesOverrides).insert(correction);
        }
      });
    } catch (_) {
      for (final path in [
        bookPath,
        coverPath,
        '$id.epub.tmp',
        if (coverPath != null) '$coverPath.tmp',
      ]) {
        if (path != null && await file(path).exists()) {
          await file(path).delete();
        }
      }
      rethrow;
    }
    return (database.select(
      database.localBooks,
    )..where((b) => b.id.equals(id))).getSingle();
  }

  Future<void> reconcile() async {
    await directory.create(recursive: true);
    final books = await database.select(database.localBooks).get();
    final keep = <String>{};
    for (final book in books) {
      if (!await file(book.filePath).exists()) {
        await (database.delete(
          database.localBooks,
        )..where((b) => b.id.equals(book.id))).go();
      } else {
        keep.add(book.filePath);
        if (book.coverPath != null) keep.add(book.coverPath!);
      }
    }
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is File &&
          !keep.contains(p.basename(entity.path)) &&
          RegExp(
            r'^[a-f0-9]{64}(?:-cover-\d+)?(?:\.(?:epub|png|jpg|webp))(?:\.tmp)?$',
          ).hasMatch(p.basename(entity.path))) {
        await entity.delete();
      }
    }
  }

  Future<void> edit(
    LocalBook book, {
    required String title,
    required String author,
    String? series,
    required Set<int> collections,
    SeriesOverride? correction,
    File? cover,
  }) async {
    if (correction != null && correction.bookId != book.id) {
      throw ArgumentError('Series override belongs to another book');
    }
    if (title.trim().isEmpty) throw const FormatException('Title is required');
    String? coverPath = book.coverPath;
    if (cover != null) {
      final extension = p.extension(cover.path).toLowerCase();
      if (!['.jpg', '.jpeg', '.png', '.webp'].contains(extension) ||
          await cover.length() > 12 * 1024 * 1024) {
        throw const FormatException(
          'Choose a JPEG, PNG or WebP image under 12 MB',
        );
      }
      coverPath =
          '${book.id}-cover-${DateTime.now().microsecondsSinceEpoch}${extension == '.jpeg' ? '.jpg' : extension}';
      final staging = file('$coverPath.tmp');
      await cover.copy(staging.path);
      await staging.rename(file(coverPath).path);
    }
    await database.transaction(() async {
      if (correction == null) {
        await (database.delete(
          database.seriesOverrides,
        )..where((s) => s.bookId.equals(book.id))).go();
      } else {
        // Clearing the volume must write SQL NULL, not omit the column.
        await database
            .into(database.seriesOverrides)
            .insertOnConflictUpdate(correction.toCompanion(false));
      }
      await (database.update(
        database.localBooks,
      )..where((b) => b.id.equals(book.id))).write(
        LocalBooksCompanion(
          title: Value(title.trim()),
          author: Value(author.trim()),
          series: series == null ? const Value.absent() : Value(series.trim()),
          coverPath: Value(coverPath),
        ),
      );
      await (database.delete(
        database.libraryCollectionBooks,
      )..where((r) => r.bookId.equals(book.id))).go();
      for (final id in collections) {
        await database
            .into(database.libraryCollectionBooks)
            .insert(
              LibraryCollectionBooksCompanion.insert(
                bookId: book.id,
                collectionId: id,
              ),
            );
      }
    });
    if (book.coverPath != null &&
        book.coverPath != coverPath &&
        await file(book.coverPath!).exists()) {
      await file(book.coverPath!).delete();
    }
  }

  Future<void> deleteBook(LocalBook book) async {
    await (database.delete(
      database.localBooks,
    )..where((b) => b.id.equals(book.id))).go();
    for (final path in [book.filePath, book.coverPath]) {
      if (path != null && await file(path).exists()) await file(path).delete();
    }
  }

  Future<void> saveProgress(String id, String? cfi, double progress) async {
    final book = await (database.select(
      database.localBooks,
    )..where((b) => b.id.equals(id))).getSingle();
    await (database.update(
      database.localBooks,
    )..where((b) => b.id.equals(id))).write(
      LocalBooksCompanion(
        lastReadAt: Value(DateTime.now()),
        lastLocation: cfi == null ? const Value.absent() : Value(cfi),
        progress: Value(progress.clamp(0, 1)),
        completedAt: progress >= .999 && book.completedAt == null
            ? Value(DateTime.now())
            : const Value.absent(),
      ),
    );
  }

  Future<void> markCompleted(LocalBook book, bool completed) =>
      (database.update(database.localBooks)..where((b) => b.id.equals(book.id)))
          .write(
            LocalBooksCompanion(
              completedAt: Value(completed ? DateTime.now() : null),
            ),
          )
          .then((_) {});

  Future<void> savePreference(String name, String value) => database
      .into(database.libraryPreferences)
      .insertOnConflictUpdate(
        LibraryPreferencesCompanion.insert(name: name, value: value),
      )
      .then((_) {});
  Future<String?> preference(String name) async => (await (database.select(
    database.libraryPreferences,
  )..where((r) => r.name.equals(name))).getSingleOrNull())?.value;

  Future<void> addCollection(String name) async {
    if (name.trim().isEmpty) return;
    await database
        .into(database.libraryCollections)
        .insert(
          LibraryCollectionsCompanion.insert(
            name: name.trim(),
            position: Value(DateTime.now().millisecondsSinceEpoch),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> renameCollection(int id, String name) async {
    if (name.trim().isEmpty) return;
    await (database.update(database.libraryCollections)
          ..where((r) => r.id.equals(id)))
        .write(LibraryCollectionsCompanion(name: Value(name.trim())));
  }

  Future<void> deleteCollection(int id) => (database.delete(
    database.libraryCollections,
  )..where((r) => r.id.equals(id))).go().then((_) {});
}

List<LocalBook> filterBooks(
  List<LocalBook> books,
  List<LibraryCollection> collections,
  List<LibraryCollectionBook> memberships, {
  String query = '',
  int? collection,
  bool unclassified = false,
  SeriesIndex? index,
  ReadingFilter filter = ReadingFilter.all,
  LibrarySort sort = LibrarySort.recent,
}) {
  final needle = query.trim().toLowerCase();
  final names = {for (final c in collections) c.id: c.name};
  final byBook = <String, Set<int>>{};
  for (final row in memberships) {
    (byBook[row.bookId] ??= {}).add(row.collectionId);
  }
  final result = books.where((book) {
    final ids = byBook[book.id] ?? const <int>{};
    if (unclassified && ids.isNotEmpty) return false;
    if (collection != null && !ids.contains(collection)) return false;
    if (filter == ReadingFilter.completed && book.completedAt == null) {
      return false;
    }
    if (filter == ReadingFilter.unread &&
        (book.lastReadAt != null || book.completedAt != null)) {
      return false;
    }
    if (filter == ReadingFilter.reading &&
        (book.lastReadAt == null || book.completedAt != null)) {
      return false;
    }
    return needle.isEmpty ||
        [
          book.title,
          book.author,
          if (index == null)
            book.series
          else
            index.books[book.id]?.key?.name ?? '',
          ...ids.map((id) => names[id] ?? ''),
        ].any((text) => text.toLowerCase().contains(needle));
  }).toList();
  result.sort((a, b) {
    final order = switch (sort) {
      LibrarySort.recent => (b.lastReadAt ?? b.importedAt).compareTo(
        a.lastReadAt ?? a.importedAt,
      ),
      LibrarySort.imported => b.importedAt.compareTo(a.importedAt),
      LibrarySort.title => a.title.toLowerCase().compareTo(
        b.title.toLowerCase(),
      ),
      LibrarySort.author => a.author.toLowerCase().compareTo(
        b.author.toLowerCase(),
      ),
      LibrarySort.progress => b.progress.compareTo(a.progress),
    };
    return order == 0 ? a.id.compareTo(b.id) : order;
  });
  return result;
}
