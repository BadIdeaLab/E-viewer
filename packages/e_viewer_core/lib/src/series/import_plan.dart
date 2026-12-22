import 'dart:io';

import 'package:flutter/foundation.dart';

import '../data/epub_metadata.dart';
import '../data/library_database.dart';
import '../data/library_repository.dart';
import 'extra_matcher.dart';
import 'series_index.dart';

typedef ImportSource = ({String name, String? path});
typedef ImportReport = ({int added, int skipped, List<String> failures});

enum Detection { automatic, filename, metadata, manual }

enum ReviewStep { series, extra, duplicates }

typedef ReviewTarget = ({String groupId, ReviewStep step, String? itemId});

enum ReviewIssue {
  origin,
  author,
  target,
  source,
  position,
  custom,
  ambiguous,
  manual,
}

class SeriesChoice {
  const SeriesChoice.auto() : target = null, standalone = false;
  const SeriesChoice.manual(SeriesKey this.target) : standalone = false;
  const SeriesChoice.standalone() : target = null, standalone = true;
  final SeriesKey? target;
  final bool standalone;
  bool get automatic => !standalone && target == null;
}

class ImportItem {
  ImportItem(this.file, this.name, this.book, this.warning, this.numberHint);
  final File file;
  final String name;
  final SeriesBook book;
  final String? warning;
  final NameHint? numberHint;
  late final stem = _stem(name);
  ExtraMatch? fileExtra;
  ExtraMatch? titleExtra;
  NameHint? get hint => numberHint ?? fileExtra?.hint;
  ExtraMatch? get suggestion => switch (mode) {
    Detection.metadata => titleExtra,
    Detection.filename => fileExtra,
    _ => fileExtra ?? titleExtra,
  };
  bool get shortened => suggestion?.shortened == true;

  bool get conflictingExtras {
    final file = fileExtra?.hint.value;
    final title = titleExtra?.hint.value;
    return edited == null &&
        file != null &&
        title != null &&
        file.compare(title) != 0;
  }

  String get id => book.id;
  Detection mode = Detection.automatic;
  SeriesChoice? selection;
  Volume? edited;
  bool omitted = false;

  Volume proposedPosition(Volume detected, {required bool reviewFile}) {
    if (edited != null) return edited!;
    if (mode == Detection.filename) return hint?.value ?? unnumbered;
    // An inferred text label cannot displace an established main volume.
    if (detected.number != null && numberHint == null) return detected;
    final file = evidence.filename;
    if (reviewFile && file != null) return file.value;
    if (shortened) return suggestion!.hint.value;
    return detected;
  }

  SeriesBook get evidence => (
    id: id,
    title: book.title,
    author: book.author,
    series: book.series,
    titleFromFile: book.titleFromFile,
    position: book.position,
    filename: mode == Detection.metadata ? null : hint,
  );
}

class ImportGroup {
  ImportGroup(
    this.items,
    this.detected,
    this.origin,
    this.issues,
    this.choice,
    this.suggested,
  );
  final List<ImportItem> items;
  final SeriesKey? detected;
  final SeriesKey? origin;
  final Set<ReviewIssue> issues;
  final SeriesChoice? choice;
  final SeriesKey? suggested;
  bool keepConflicts = false;
  Detection get mode => items.first.mode;
  String get author => suggested?.author ?? items.first.book.author;
  bool get pending => choice == null;
  SeriesKey? get target =>
      issues.contains(ReviewIssue.origin) ? origin : detected;
  late final String identity = (items.map((i) => i.id).toList()..sort()).join(
    ':',
  );
}

String _leaf(String name) => name.replaceAll('\\', '/').split('/').last.trim();

String? _stem(String name) {
  if (name.length > 512 ||
      !name.toLowerCase().endsWith('.epub') ||
      RegExp(r'[\x00-\x1f\x7f]').hasMatch(name)) {
    return null;
  }
  final stem = name.substring(0, name.length - 5).trim();
  return stem.isEmpty || stem == '.' || stem == '..' ? null : stem;
}

class ImportPlan {
  ImportPlan._(
    this._library,
    this._overrides,
    this.items,
    this.skipped,
    this.invalid,
    this.origin,
    this.existing,
  ) {
    _rebuild();
  }
  final List<SeriesBook> _library;
  final Map<String, SeriesOverride> _overrides;
  final List<ImportItem> items;
  final List<String> skipped, invalid;
  final SeriesKey? origin;
  final Map<SeriesKey, int> existing;
  // Suggestions from this batch are not persisted books or inventory counts.
  final targets = <SeriesKey, int>{};
  final groups = <ImportGroup>[];
  final _corrections = <String, SeriesOverride>{};
  late SeriesIndex preview;
  Detection mode = Detection.automatic;
  int get selected => items.length + skipped.length + invalid.length;
  Iterable<ImportItem> get active => items.where((i) => !i.omitted);
  bool conflicts(ImportGroup g) =>
      g.items.any((i) => preview.duplicates.contains(i.id));
  // One actionable destination per group. Resolving it may expose another
  // decision in the same group, so never queue offsets or old group objects.
  ReviewTarget? reviewTarget(ImportGroup group) {
    if (group.pending) {
      final extra = group.items
          .where(
            (item) => item.selection?.target != null && item.conflictingExtras,
          )
          .firstOrNull;
      return (
        groupId: group.identity,
        step: extra == null ? ReviewStep.series : ReviewStep.extra,
        itemId: extra?.id,
      );
    }
    if (conflicts(group) && !group.keepConflicts) {
      return (
        groupId: group.identity,
        step: ReviewStep.duplicates,
        itemId: null,
      );
    }
    return null;
  }

  Iterable<ReviewTarget> get pendingReviews =>
      groups.map(reviewTarget).whereType<ReviewTarget>();
  bool get canImport => groups.isNotEmpty && pendingReviews.isEmpty;
  SeriesKey? destination(ImportGroup g) => g.target;
  bool inferredFromTitles(ImportGroup g) =>
      g.choice?.automatic == true &&
      g.items.every((i) => preview.books[i.id]!.source == SeriesSource.title);

  int existingCount(SeriesKey? target) {
    if (target == null) return 0;
    return preview.members[target]?.where(_oldIds.contains).length ??
        existing[target] ??
        0;
  }

  late final _oldIds = _library.map((b) => b.id).toSet();

  static Future<ImportPlan> scan(
    Iterable<ImportSource> sources,
    List<LocalBook> library,
    Map<String, SeriesOverride> overrides, {
    SeriesKey? origin,
  }) async {
    final previous = library.map(describeBook).toList();
    final current = SeriesIndex.build(previous, overrides);
    final existing = {
      for (final e in current.members.entries) e.key: e.value.length,
    };
    final seen = library.map((b) => b.contentHash).toSet();
    final items = <ImportItem>[];
    final skipped = <String>[], invalid = <String>[];
    for (final source in sources) {
      final name = _leaf(source.name);
      try {
        final path = source.path;
        if (path == null) throw const FormatException('No file');
        final meta = await compute(inspectEpub, path);
        if (!seen.add(meta.hash)) {
          skipped.add(name);
          continue;
        }
        final stem = _stem(name);
        final hint = stem == null ? null : parseSeriesName(stem);
        final book = (
          id: meta.hash,
          title: meta.titleFromFile ? stem ?? name : meta.title,
          author: meta.author,
          series: meta.series,
          titleFromFile: meta.titleFromFile,
          position: meta.position,
          filename: null,
        );
        items.add(
          ImportItem(File(path), name, book, meta.collectionWarning, hint),
        );
      } catch (_) {
        invalid.add(name);
      }
    }
    return ImportPlan._(
      previous,
      {...overrides},
      items,
      skipped,
      invalid,
      origin,
      existing,
    );
  }

  // Recompute after a source change, omission or reassignment. Only main
  // volumes and explicit series supply prefixes, never the suggested extras.
  void _matchExtras() {
    final names = {for (final key in existing.keys) key.name};
    final numbers = <String, Set<int>>{};
    void collect(NameHint? hint) {
      if (hint == null || hint.value.number == null) return;
      if (hint.kind == HintKind.bare) {
        final prefix = normalizeSeries(hint.prefix);
        final vols = numbers[prefix] ??= {};
        vols.add(hint.value.number!);
        if (vols.length < 2) return;
      }
      names.add(hint.prefix);
    }

    for (final row in _library) {
      if (_overrides.containsKey(row.id) || row.series.isNotEmpty) continue;
      collect(titleHint(row) ?? row.filename);
    }
    for (final i in active) {
      i.fileExtra = null;
      i.titleExtra = null;
      if (i.selection?.standalone == true) continue;
      final target = i.selection?.target;
      if (target != null) {
        names.add(target.name);
        continue;
      }
      if (i.mode == Detection.filename && i.numberHint != null) {
        names.add(i.numberHint!.prefix);
      } else if (i.mode != Detection.metadata) {
        collect(i.numberHint);
      }
      if (i.mode != Detection.filename) {
        if (i.book.series.isNotEmpty) names.add(i.book.series);
        collect(titleHint(i.book));
      }
    }
    final matcher = ExtraMatcher(names);
    for (final row in _library) {
      final edit = _overrides[row.id];
      if (edit?.name.isEmpty == true || row.titleFromFile) continue;
      final value = overridePosition(edit) ?? row.filename?.value;
      matcher.addPart(
        row.id,
        row.title,
        confirmedSeries: edit?.name ?? row.series,
        label: value?.isExtra == true ? value?.label : null,
      );
    }
    for (final i in active) {
      if (i.selection?.standalone == true) continue;
      if (i.mode != Detection.metadata && i.stem != null) {
        matcher.addPart(i.id, i.stem!);
      }
      if (i.mode != Detection.filename && !i.book.titleFromFile) {
        matcher.addPart(i.id, i.book.title);
      }
    }
    for (final i in active) {
      if (i.selection?.standalone == true) continue;
      final name = i.selection?.target?.name;
      if (i.mode != Detection.metadata &&
          i.stem != null &&
          i.numberHint == null) {
        i.fileExtra = matcher.match(
          i.id,
          i.stem!,
          target: name,
          assigned: name != null,
        );
      }
      if (i.mode != Detection.filename &&
          !i.book.titleFromFile &&
          titleHint(i.evidence) == null) {
        i.titleExtra = matcher.match(
          i.id,
          i.book.title,
          target: name,
          assigned: name != null,
        );
      }
    }
  }

  void changeMode(Detection next, {ImportGroup? group}) {
    if (group == null) mode = next;
    for (final item in group?.items ?? items) {
      item.mode = next;
    }
    _rebuild();
  }

  void choose(ImportGroup group, SeriesChoice choice) =>
      assign(group.items, choice);
  void assign(Iterable<ImportItem> selected, SeriesChoice choice) {
    for (final item in selected) {
      item.selection = choice.automatic ? null : choice;
      if (choice.automatic) item.mode = Detection.automatic;
    }
    _rebuild();
  }

  void setPosition(ImportItem item, Volume? value) {
    item.edited = value;
    _rebuild();
  }

  void omit(ImportItem item, bool value) {
    item.omitted = value;
    _rebuild();
  }

  // Recompute derived state from stable per-file decisions, never list offsets.
  void _rebuild() {
    final acknowledged = {
      for (final g in groups)
        if (g.keepConflicts) _signature(g),
    };
    groups.clear();
    _corrections.clear();
    _matchExtras();
    final rows = [..._library, for (final item in active) item.evidence];
    final edits = {..._overrides};
    for (final i in active) {
      final selected = i.selection;
      if (selected != null) {
        edits[i.id] = selected.standalone
            ? excludeBook(i.id)
            : selected.target!.assign(i.id);
      }
    }
    final base = SeriesIndex.build(rows, edits);
    targets
      ..clear()
      ..addAll(existing);
    for (final i in active) {
      final chosen = i.selection?.target;
      final key = chosen ?? base.books[i.id]?.key;
      if (key != null && (chosen != null || base.books[i.id]?.volume != null)) {
        targets.putIfAbsent(key, () => 0);
      }
    }
    final buckets = <Object, List<ImportItem>>{};
    for (final item in active) {
      final hint = item.evidence.filename;
      final target = base.books[item.id]!.key;
      final selection = item.selection;
      final name =
          hint?.prefix ??
          item.titleExtra?.hint.prefix ??
          (item.mode == Detection.filename ? null : target?.name);
      final Object bucket;
      if (selection != null) {
        bucket = (item.mode, selection.target ?? item.id, true);
      } else if (item.shortened) {
        bucket = (
          item.mode,
          normalizeSeries(name!),
          normalizeSeries(item.suggestion!.cut),
        );
      } else if (name == null) {
        bucket = (item.mode, target ?? item.id, false);
      } else {
        bucket = (item.mode, normalizeSeries(name), false);
      }
      (buckets[bucket] ??= []).add(item);
    }
    for (final members in buckets.values) {
      groups.add(_prepare(members, base));
    }
    preview = SeriesIndex.build(rows, {..._overrides, ..._corrections});
    for (final g in groups) {
      g.items.sort((a, b) => compareBooks(a.book, b.book, preview.books));
      g.keepConflicts =
          !g.pending && conflicts(g) && acknowledged.contains(_signature(g));
    }
  }

  String _signature(ImportGroup group) {
    final key = group.detected;
    final members = key == null ? null : preview.members[key];
    return [
      group.identity,
      key?.name,
      key?.author,
      for (final id in members ?? const <String>[])
        (id, preview.books[id]?.position),
    ].toString();
  }

  ImportGroup _prepare(List<ImportItem> members, SeriesIndex base) {
    final first = members.first;
    final choice = first.selection;
    final issues = <ReviewIssue>{};
    final authors = {
      for (final i in members) normalizeSeries(i.book.author): i.book.author,
    };
    final hints = members
        .map((i) => i.evidence.filename ?? i.titleExtra?.hint)
        .whereType<NameHint>()
        .toList();
    final keys = members.map((i) => base.books[i.id]!.key).toSet();
    final names = hints.map((h) => h.prefix).toList()..sort();
    final prefix = names.firstOrNull ?? keys.firstOrNull?.name;
    final shortened = members.any((item) => item.shortened);
    final matches = (shortened ? targets : existing).keys
        .where(
          (k) =>
              prefix != null &&
              normalizeSeries(k.name) == normalizeSeries(prefix),
        )
        .toList();
    final known = authors.values.where((a) => a.isNotEmpty).toList()..sort();
    final candidate = matches.length == 1
        ? matches.single
        : prefix == null
        ? null
        : SeriesKey(prefix, known.firstOrNull ?? '');
    final shared = keys.length == 1 ? keys.first : null;
    final forced = first.mode == Detection.filename;
    var target = choice != null
        ? choice.target
        : forced
        ? candidate
        : shared;
    if (choice == null) {
      if (first.mode == Detection.manual || (forced && hints.isEmpty)) {
        if (forced && hints.isEmpty) target = null;
        issues.add(ReviewIssue.manual);
      }
      if (prefix != null) {
        if (authors.length > 1 ||
            authors.containsKey('') ||
            (matches.length == 1 &&
                !authors.containsKey(normalizeSeries(matches.single.author)))) {
          issues.add(ReviewIssue.author);
        }
        if (matches.length > 1 || keys.length > 1) {
          issues.add(ReviewIssue.target);
        }
        if (shortened) {
          issues.add(ReviewIssue.custom);
        }
        if (shared == null && hints.any((h) => h.value.isExtra)) {
          issues.add(ReviewIssue.target);
        }
        if (shared == null && members.length > 1 && hints.isNotEmpty) {
          issues.add(ReviewIssue.target);
        }
      }
      for (final i in members) {
        final row = i.evidence;
        final hint = row.filename;
        final title = titleHint(row) ?? i.titleExtra?.hint;
        final sequence = metadataPosition(row.position);
        if (i.warning != null || (row.position != null && sequence == null)) {
          issues.add(ReviewIssue.ambiguous);
        }
        if (i.titleExtra != null &&
            row.series.isNotEmpty &&
            normalizeSeries(row.series) !=
                normalizeSeries(i.titleExtra!.hint.prefix)) {
          issues.add(ReviewIssue.source);
        }
        if (hint != null) {
          final raw = row.series.isNotEmpty ? row.series : title?.prefix;
          if (raw != null &&
              normalizeSeries(raw) != normalizeSeries(hint.prefix)) {
            issues.add(ReviewIssue.source);
          }
          final other = sequence ?? title?.value;
          if (other != null &&
              other.compare(hint.value) != 0 &&
              i.edited == null) {
            issues.add(ReviewIssue.position);
          }
        }
        if (sequence != null &&
            title != null &&
            sequence.compare(title.value) != 0 &&
            i.edited == null) {
          issues.add(ReviewIssue.position);
        }
      }
      if (issues.isNotEmpty && candidate != null && hints.isNotEmpty) {
        target = candidate;
      }
      if (origin != null && target != origin) issues.add(ReviewIssue.origin);
    }

    // Choosing a series resolves membership, not a disagreement over labels.
    if (choice?.target != null && members.any((i) => i.conflictingExtras)) {
      issues.add(ReviewIssue.position);
    }

    for (final item in members) {
      final detected = base.books[item.id]!;
      final value = item.proposedPosition(
        detected.position,
        reviewFile: issues.isNotEmpty || choice?.target != null,
      );
      if (choice?.standalone == true) {
        _corrections[item.id] = excludeBook(item.id);
      } else if (target != null &&
          (choice?.target != null ||
              target != detected.key ||
              value != detected.position ||
              item.edited != null)) {
        _corrections[item.id] = target.assign(
          item.id,
          position:
              item.edited != null ||
                  item.shortened ||
                  value != detected.position
              ? value
              : null,
        );
      }
    }
    return ImportGroup(
      members,
      target,
      origin,
      issues,
      issues.isNotEmpty ? null : choice ?? const SeriesChoice.auto(),
      choice?.target ?? candidate ?? target,
    );
  }

  Future<ImportReport> commit(LibraryRepository repository) async {
    if (!canImport) throw StateError('Review the target series first');
    final db = repository.database;
    final latest = await db.select(db.localBooks).get();
    final changes = await db.select(db.seriesOverrides).get();
    if (!mapEquals(
          {for (final b in _library) b.id: b},
          {for (final b in latest) b.id: describeBook(b)},
        ) ||
        !mapEquals(_overrides, {for (final e in changes) e.bookId: e})) {
      throw const ReviewChanged();
    }
    final failures = [...invalid];
    final count = skipped.length + items.where((i) => i.omitted).length;
    for (final item in active) {
      try {
        if (await compute(contentHash, item.file.path) != item.id) {
          failures.add(item.book.title);
        }
      } catch (_) {
        failures.add(item.book.title);
      }
    }
    if (failures.length > invalid.length) {
      if (active.length > 1) throw const ReviewChanged();
      return (added: 0, skipped: count, failures: failures);
    }
    var added = 0, duplicates = count;
    for (final item in active) {
      try {
        final saved = await repository.importBook(
          item.file,
          expectedHash: item.id,
          displayTitle: item.book.title,
          filename: item.evidence.filename,
          correction: _corrections[item.id],
        );
        if (saved == null) {
          duplicates++;
        } else {
          added++;
        }
      } catch (_) {
        failures.add(item.book.title);
      }
    }
    return (added: added, skipped: duplicates, failures: failures);
  }
}

class ReviewChanged implements Exception {
  const ReviewChanged();
}
