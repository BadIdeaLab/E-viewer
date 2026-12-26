import 'dart:async';
import 'package:flutter/foundation.dart';
import 'data/library_database.dart';
import 'data/library_repository.dart';
import 'reader_diagnostics.dart';
import 'series/series_index.dart';
import 'series/shelf_entries.dart';

class LibraryModel extends ChangeNotifier {
  LibraryModel(this.repository);
  final LibraryRepository repository;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  List<LocalBook> _books = [];
  List<LocalBook> get books => _books;
  Map<String, LocalBook> _byId = {};
  Map<String, SeriesOverride> overrides = {};
  SeriesIndex? _index;
  SeriesIndex get index =>
      _index ??= SeriesIndex.build(books.map(describeBook), overrides);
  set books(List<LocalBook> rows) {
    if (rows.length != _byId.length ||
        rows.any((b) {
          final old = _byId[b.id];
          return old == null || describeBook(old) != describeBook(b);
        })) {
      _index = null;
    }
    _books = rows;
    _byId = {for (final b in rows) b.id: b};
  }

  ShelfMode mode = ShelfMode.series;
  bool unclassified = false;
  List<LibraryCollection> collections = [];
  List<LibraryCollectionBook> memberships = [];
  bool grid = true;
  bool busy = false;

  TraceScenario? nextTrace;

  TraceScenario? consumeTrace() {
    final value = nextTrace;
    if (value != null) change(() => nextTrace = null);
    return readerDiagnostics ? value : null;
  }

  String query = '';
  int? collection;
  LibrarySort sort = LibrarySort.recent;
  ReadingFilter filter = ReadingFilter.all;
  bool _disposed = false;
  Future<void> initialize() async {
    await repository.reconcile();
    grid = await repository.preference('grid') != 'false';
    final savedMode = await repository.preference('shelfMode');
    mode =
        ShelfMode.values.where((m) => m.name == savedMode).firstOrNull ??
        ShelfMode.series;
    final savedSort = await repository.preference('sort');
    sort =
        LibrarySort.values.where((s) => s.name == savedSort).firstOrNull ??
        LibrarySort.recent;
    final db = repository.database;
    books = await db.select(db.localBooks).get();
    _setOverrides(await db.select(db.seriesOverrides).get());
    collections = await db.select(db.libraryCollections).get();
    memberships = await db.select(db.libraryCollectionBooks).get();
    _subscriptions.addAll([
      db.select(db.seriesOverrides).watch().listen((rows) {
        _setOverrides(rows);
        _notify();
      }),
      db.select(db.localBooks).watch().listen((rows) {
        books = rows;
        _notify();
      }),
      db.select(db.libraryCollections).watch().listen((rows) {
        collections = rows..sort((a, b) => a.position.compareTo(b.position));
        if (!rows.any((c) => c.id == collection)) collection = null;
        _notify();
      }),
      db.select(db.libraryCollectionBooks).watch().listen((rows) {
        memberships = rows;
        _notify();
      }),
    ]);
  }

  List<LocalBook> get visible => filterBooks(
    books,
    collections,
    memberships,
    query: query,
    collection: collection,
    unclassified: unclassified,
    index: index,
    filter: filter,
    sort: sort,
  );
  LocalBook? get continuing => mostRecentUnfinished(books);
  List<ShelfEntry> get entries =>
      shelfEntries(index, _byId, visible, mode, sort);

  List<LocalBook> volumes(SeriesKey key) => [
    for (final id in index.members[key] ?? const <String>[]) _byId[id]!,
  ];

  void _setOverrides(List<SeriesOverride> rows) {
    overrides = {for (final r in rows) r.bookId: r};
    _index = null;
  }

  Future<void> setMode(ShelfMode next) async {
    mode = next;
    _notify();
    await repository.savePreference('shelfMode', next.name);
  }

  void selectCollection(int? id, {bool uncategorized = false}) {
    collection = id;
    unclassified = uncategorized;
    _notify();
  }

  List<LibraryCollection> categories(String id) {
    final ids = memberships
        .where((r) => r.bookId == id)
        .map((r) => r.collectionId)
        .toSet();
    return collections.where((c) => ids.contains(c.id)).toList();
  }

  void change(VoidCallback change) {
    change();
    _notify();
  }

  Future<void> toggleView() async {
    grid = !grid;
    _notify();
    await repository.savePreference('grid', '$grid');
  }

  Future<void> setSort(LibrarySort value) async {
    sort = value;
    _notify();
    await repository.savePreference('sort', value.name);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final sub in _subscriptions) {
      unawaited(sub.cancel());
    }
    super.dispose();
  }
}
