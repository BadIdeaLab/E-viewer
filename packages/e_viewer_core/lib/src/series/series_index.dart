import '../data/library_database.dart';
import 'extra_matcher.dart';
import 'volume.dart';
export 'volume.dart';

/// The original display spelling never becomes part of an identity comparison.
class SeriesKey {
  SeriesKey(String name, String author)
    : name = name.trim(),
      author = author.trim(),
      _identity = (normalizeSeries(name), normalizeSeries(author));

  final String name;
  final String author;
  final (String, String) _identity;

  @override
  bool operator ==(Object other) =>
      other is SeriesKey && _identity == other._identity;
  @override
  int get hashCode => _identity.hashCode;

  SeriesOverride assign(String bookId, {int? volume, Volume? position}) =>
      SeriesOverride(
        bookId: bookId,
        name: name,
        author: author,
        volume: position?.number ?? volume,
        volumeLabel: position == null ? null : position.label ?? '',
      );
}

SeriesOverride excludeBook(String id) =>
    SeriesOverride(bookId: id, name: '', author: '');

Volume? overridePosition(SeriesOverride? edit) {
  if (edit == null) return null;
  if (edit.volume != null) return numbered(edit.volume!, edit.volumeLabel);
  final label = edit.volumeLabel;
  return label == null
      ? null
      : label.isEmpty
      ? unnumbered
      : extra(label);
}

typedef SeriesBook = ({
  String id,
  String title,
  String author,
  String series,
  bool titleFromFile,
  String? position,
  NameHint? filename,
});

SeriesBook describeBook(LocalBook book) {
  final series = book.filenameSeries;
  final label = book.filenameLabel;
  final kind = HintKind.values
      .where((k) => k.name == book.filenameKind)
      .firstOrNull;
  final value = kind == HintKind.special || kind == HintKind.custom
      ? (label == null ? null : extra(label))
      : metadataPosition(label);
  return (
    id: book.id,
    title: book.title,
    author: book.author,
    series: book.series,
    titleFromFile: book.titleFromFile == true,
    position: book.seriesPosition,
    filename: series == null || kind == null || value == null
        ? null
        : (prefix: series, kind: kind, value: value),
  );
}

enum SeriesSource { manual, excluded, metadata, title, filename, unknown }

typedef SeriesInfo = ({SeriesKey? key, Volume position, SeriesSource source});

extension SeriesVolume on SeriesInfo {
  int? get volume => position.number;
}

int compareBooks(SeriesBook a, SeriesBook b, Map<String, SeriesInfo> info) {
  final order = info[a.id]!.position.compare(info[b.id]!.position);
  if (order != 0) return order;
  final title = a.title.compareTo(b.title);
  return title == 0 ? a.id.compareTo(b.id) : title;
}

NameHint? titleHint(SeriesBook row) {
  if (row.titleFromFile) return null;
  return parseSeriesName(row.title) ??
      embeddedRoman(
        row.title,
        series: row.series.isNotEmpty
            ? row.series
            : row.filename?.value.number != null
            ? row.filename?.prefix
            : null,
        number:
            metadataPosition(row.position)?.number ??
            row.filename?.value.number,
      );
}

/// Full-library evidence, independent of filters, reading progress and layout.
class SeriesIndex {
  SeriesIndex._(this.books, this.members, this.duplicates, this.suggestions);

  final Map<String, SeriesInfo> books;
  final Map<SeriesKey, List<String>> members;
  final Set<String> duplicates;
  final Map<String, ExtraMatch> suggestions;

  factory SeriesIndex.build(
    Iterable<SeriesBook> input,
    Map<String, SeriesOverride> overrides,
  ) {
    final rows = {for (final row in input) row.id: row};
    final info = <String, SeriesInfo>{};
    final groups = <SeriesKey, List<String>>{};
    final candidates = <(SeriesKey, HintKind), List<String>>{};
    final titles = <String, SeriesSource>{};

    for (final row in rows.values) {
      final edit = overrides[row.id];
      final title = titleHint(row);
      final file = row.filename;
      final hint = title ?? file;
      final fromFile = file != null && title == null;
      final position =
          overridePosition(edit) ??
          metadataPosition(row.position) ??
          title?.value ??
          file?.value ??
          unnumbered;
      SeriesKey? key;
      var source = SeriesSource.unknown;
      if (edit != null) {
        if (edit.name.isEmpty) {
          source = SeriesSource.excluded;
        } else {
          key = SeriesKey(edit.name, edit.author);
          source = SeriesSource.manual;
        }
      } else if (row.series.trim().isNotEmpty) {
        key = SeriesKey(row.series, row.author);
        source = SeriesSource.metadata;
      } else if (hint != null &&
          !hint.value.isExtra &&
          row.author.trim().isNotEmpty) {
        final possible = SeriesKey(hint.prefix, row.author);
        (candidates[(possible, hint.kind)] ??= []).add(row.id);
        titles[row.id] = fromFile ? SeriesSource.filename : SeriesSource.title;
      }
      if (key != null) (groups[key] ??= []).add(row.id);
      info[row.id] = (key: key, position: position, source: source);
    }

    // Resolve main volumes first. Text alone must never establish a series.
    final explicit = groups.keys.toSet();
    for (final entry in candidates.entries) {
      final (key, kind) = entry.key;
      final ids = entry.value;
      if (kind == HintKind.bare &&
          !explicit.contains(key) &&
          ids.map((id) => info[id]!.volume).whereType<int>().toSet().length <
              2) {
        continue;
      }
      (groups[key] ??= []).addAll(ids);
      for (final id in ids) {
        info[id] = (
          key: key,
          position: info[id]!.position,
          source: titles[id]!,
        );
      }
    }

    final matcher = ExtraMatcher(groups.keys.map((key) => key.name));
    for (final row in rows.values) {
      final current = info[row.id]!;
      if (current.source == SeriesSource.excluded || row.titleFromFile) {
        continue;
      }
      matcher.addPart(
        row.id,
        row.title,
        confirmedSeries: current.key?.name,
        label: current.position.isExtra ? current.position.label : null,
      );
    }
    final suggestions = <String, ExtraMatch>{};
    for (final row in rows.values) {
      final current = info[row.id]!;
      if (current.source == SeriesSource.excluded ||
          current.position.number != null ||
          overridePosition(overrides[row.id]) != null) {
        continue;
      }
      final title = row.titleFromFile
          ? null
          : matcher.match(
              row.id,
              row.title,
              target: current.key?.name,
              assigned: current.source == SeriesSource.manual,
            );
      if (title != null) suggestions[row.id] = title;
      final file = row.filename;
      final stored = file != null && file.value.isExtra ? file : null;
      final hint = stored ?? title?.hint;
      if (hint == null || (stored == null && title!.shortened)) continue;
      if (current.key == null && row.author.trim().isEmpty) continue;
      final key = current.key ?? SeriesKey(hint.prefix, row.author);
      if (!groups.containsKey(key)) continue;
      if (current.key == null) groups[key]!.add(row.id);
      info[row.id] = (
        key: key,
        position: hint.value,
        source: current.key != null
            ? current.source
            : stored != null
            ? SeriesSource.filename
            : SeriesSource.title,
      );
    }

    final duplicates = <String>{};
    for (final ids in groups.values) {
      ids.sort((a, b) => compareBooks(rows[a]!, rows[b]!, info));
      for (var i = 1; i < ids.length; i++) {
        final value = info[ids[i]]!.position;
        if (value != unnumbered &&
            value.compare(info[ids[i - 1]]!.position) == 0) {
          duplicates
            ..add(ids[i - 1])
            ..add(ids[i]);
        }
      }
    }
    return SeriesIndex._(info, groups, duplicates, suggestions);
  }
}
