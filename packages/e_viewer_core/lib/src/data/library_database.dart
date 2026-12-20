import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

part 'library_database.g.dart';

class LocalBooks extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get author => text().withDefault(const Constant(''))();
  TextColumn get series => text().withDefault(const Constant(''))();
  // Selected source clues only. Never store the picker path.
  BoolColumn get titleFromFile => boolean().nullable()();
  TextColumn get seriesPosition => text().nullable()();
  TextColumn get filenameSeries => text().nullable()();
  TextColumn get filenameKind => text().nullable()();
  TextColumn get filenameLabel => text().nullable()();
  TextColumn get filePath => text()();
  TextColumn get coverPath => text().nullable()();
  TextColumn get contentHash => text().unique()();
  IntColumn get byteSize => integer()();
  DateTimeColumn get importedAt => dateTime()();
  DateTimeColumn get lastReadAt => dateTime().nullable()();
  RealColumn get progress => real().withDefault(const Constant(0))();
  TextColumn get lastLocation => text().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  @override
  Set<Column> get primaryKey => {id};
}

class LibraryCollections extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  IntColumn get position => integer().withDefault(const Constant(0))();
}

class LibraryCollectionBooks extends Table {
  TextColumn get bookId =>
      text().references(LocalBooks, #id, onDelete: KeyAction.cascade)();
  IntColumn get collectionId => integer().references(
    LibraryCollections,
    #id,
    onDelete: KeyAction.cascade,
  )();
  @override
  Set<Column> get primaryKey => {bookId, collectionId};
}

/// No row = automatic. An empty name opts this book out of grouping.
/// Author identifies the target even when this book has a different author.
@DataClassName('SeriesOverride')
class SeriesOverrides extends Table {
  TextColumn get bookId =>
      text().references(LocalBooks, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get author => text()();
  IntColumn get volume => integer().nullable()();
  // Null: inherit. Empty: explicitly unnumbered. Without a number: extra.
  TextColumn get volumeLabel => text().nullable()();
  @override
  Set<Column> get primaryKey => {bookId};
}

class LibraryPreferences extends Table {
  TextColumn get name => text()();
  TextColumn get value => text()();
  @override
  Set<Column> get primaryKey => {name};
}

@DriftDatabase(
  tables: [
    LocalBooks,
    LibraryCollections,
    LibraryCollectionBooks,
    LibraryPreferences,
    SeriesOverrides,
  ],
)
class LibraryDatabase extends _$LibraryDatabase {
  LibraryDatabase(super.executor);
  factory LibraryDatabase.open(File file) => LibraryDatabase(
    LazyDatabase(() async {
      sqlite3.tempDirectory = (await getTemporaryDirectory()).path;
      return NativeDatabase.createInBackground(file);
    }),
  );

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (_) async => customStatement('PRAGMA foreign_keys = ON'),
  );
}
