import '../data/library_database.dart';
import '../data/library_repository.dart';
import 'series_index.dart';

enum ShelfMode { series, books, collections }

class ShelfEntry {
  ShelfEntry(this.series, this.matches, this.all);
  final SeriesKey? series;
  final List<LocalBook> matches;
  final List<LocalBook> all;
  String get title => series?.name ?? all.first.title;
  String get author => series?.author ?? all.first.author;
  int get finished => all.where((b) => b.completedAt != null).length;
  bool get filtered => matches.length < all.length;

  late final DateTime recent = matches
      .map((b) => b.lastReadAt ?? b.importedAt)
      .reduce(_latest);
  late final DateTime imported = matches
      .map((b) => b.importedAt)
      .reduce(_latest);
  late final double progress =
      matches.fold<double>(0, (p, b) => p + b.progress) / matches.length;
  static DateTime _latest(DateTime a, DateTime b) => a.isAfter(b) ? a : b;
}

LocalBook? mostRecentUnfinished(Iterable<LocalBook> books) {
  LocalBook? latest;
  for (final b in books) {
    if (b.lastReadAt != null &&
        b.completedAt == null &&
        (latest == null || b.lastReadAt!.isAfter(latest.lastReadAt!))) {
      latest = b;
    }
  }
  return latest;
}

List<ShelfEntry> shelfEntries(
  SeriesIndex index,
  Map<String, LocalBook> library,
  List<LocalBook> visible,
  ShelfMode mode,
  LibrarySort sort,
) {
  final entries = <ShelfEntry>[];
  final included = <String>{};
  final groups = <SeriesKey>{};
  for (final book in visible) {
    final key = index.books[book.id]?.key;
    if (mode == ShelfMode.books || key == null) {
      entries.add(ShelfEntry(null, [book], [book]));
    } else {
      included.add(book.id);
      groups.add(key);
    }
  }
  if (groups.isEmpty) return entries;
  for (final key in groups) {
    final all = index.members[key]!.map((id) => library[id]!).toList();
    entries.add(
      ShelfEntry(key, all.where((b) => included.contains(b.id)).toList(), all),
    );
  }
  entries.sort((a, b) {
    final order = switch (sort) {
      LibrarySort.recent => b.recent.compareTo(a.recent),
      LibrarySort.imported => b.imported.compareTo(a.imported),
      LibrarySort.author => a.author.toLowerCase().compareTo(
        b.author.toLowerCase(),
      ),
      LibrarySort.title => a.title.toLowerCase().compareTo(
        b.title.toLowerCase(),
      ),
      LibrarySort.progress => b.progress.compareTo(a.progress),
    };
    if (order != 0) return order;
    final name = a.title.compareTo(b.title);
    return name != 0 ? name : a.all.first.id.compareTo(b.all.first.id);
  });
  return entries;
}
