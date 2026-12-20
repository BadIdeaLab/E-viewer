import 'dart:io';

import 'package:drift/native.dart';
import 'package:e_viewer_core/src/data/library_database.dart';
import 'package:e_viewer_core/src/data/library_repository.dart';
import 'package:e_viewer_core/src/library_model.dart';
import 'package:e_viewer_core/src/series/import_plan.dart';
import 'package:e_viewer_core/src/series/series_index.dart';
import 'package:e_viewer_core/src/series/shelf_entries.dart';
import 'package:flutter_test/flutter_test.dart';
import 'library_fixture.dart';

void main() {
  late Directory temp;
  late LibraryDatabase db;
  late LibraryRepository repo;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('preview_');
    db = LibraryDatabase(NativeDatabase.memory());
    repo = LibraryRepository(db, Directory('${temp.path}/library'));
  });
  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  Future<ImportSource> source(
    String title, {
    String series = '',
    String author = 'Writer',
  }) async {
    final f = await epubFixture(
      temp,
      name: '$title.epub',
      title: title,
      cover: false,
      series: series,
      author: author,
    );
    return (name: '$title.epub', path: f.path);
  }

  Future<List<LocalBook>> books() => db.select(db.localBooks).get();
  Future<Map<String, SeriesOverride>> edits() async => {
    for (final e in await db.select(db.seriesOverrides).get()) e.bookId: e,
  };
  Future<ImportPlan> scan(
    Iterable<ImportSource> sources, {
    SeriesKey? origin,
  }) async =>
      ImportPlan.scan(sources, await books(), await edits(), origin: origin);

  test(
    'first marked volume is automatic and a later volume joins it',
    () async {
      final key = SeriesKey('海港紀事', 'Writer');
      final first = await scan([await source('海港紀事第一集')]);
      final group = first.groups.single;
      expect(first.destination(group), key);
      expect(first.existingCount(key), 0);
      expect(group.choice?.automatic, isTrue);
      expect(first.preview.books[group.items.single.book.id]?.volume, 1);
      expect(await books(), isEmpty);
      expect((await first.commit(repo)).added, 1);
      final stored = (await books()).single;
      expect(stored.series, isEmpty);
      expect(stored.title, '海港紀事第一集');
      expect(await edits(), isEmpty);
      await repo.saveProgress(stored.id, 'saved', .32);
      final model = LibraryModel(repo);
      addTearDown(model.dispose);
      await model.initialize();
      expect(model.entries.single.series, key);
      expect(model.continuing?.id, stored.id);
      expect(model.continuing?.lastLocation, 'saved');
      model.mode = ShelfMode.books;
      expect(model.entries.single.series, isNull);
      model.mode = ShelfMode.collections;
      expect(model.entries.single.series, key);

      final next = await scan([await source('海港紀事　第二集')], origin: key);
      expect(next.destination(next.groups.single), key);
      expect(next.existingCount(key), 1);
      expect(next.canImport, isTrue);
      expect((await next.commit(repo)).added, 1);
      expect(await edits(), isEmpty);
      final index = SeriesIndex.build((await books()).map(describeBook), {});
      expect(index.members[key], [stored.id, next.items.single.book.id]);
    },
  );

  test(
    'existing singleton targets and opt-outs survive rebuilding the shelf',
    () async {
      final automatic = await source('Sea第十二冊');
      final old = (await repo.importBook(File(automatic.path!)))!;
      final meta = await source('Sky第一集', series: 'Cloud');
      await repo.importBook(File(meta.path!));
      final manual = await scan([await source('Other')]);
      final key = SeriesKey('Port', 'Writer');
      manual.choose(manual.groups.single, SeriesChoice.manual(key));
      await manual.commit(repo);
      final excluded = await scan([await source('Land第一集')]);
      excluded.choose(excluded.groups.single, const SeriesChoice.standalone());
      await excluded.commit(repo);
      final model = LibraryModel(repo);
      addTearDown(model.dispose);
      await model.initialize();
      expect(
        model.entries.map((e) => e.series),
        unorderedEquals([
          SeriesKey('Sea', 'Writer'),
          SeriesKey('Cloud', 'Writer'),
          key,
          null,
        ]),
      );
      expect(
        model.entries.singleWhere((e) => e.series == null).title,
        'Land第一集',
      );
      expect(model.volumes(SeriesKey('Sea', 'Writer')).single, old);
      expect(await edits(), hasLength(2));
    },
  );

  test(
    'scan 26 EPUBs without importing; 3 existing, 23 added, no duplicates',
    () async {
      final sources = [
        for (var i = 1; i <= 26; i++) await source('Harbor 第$i集'),
      ];
      final all = await scan(sources.reversed);
      expect(all.groups.single.detected, SeriesKey('Harbor', 'Writer'));
      expect(all.groups.single.items.first.book.title, 'Harbor 第1集');
      expect(all.selected, 26);
      expect(all.canImport, isTrue);
      expect(await books(), isEmpty);
      expect(await repo.directory.exists(), isFalse);
      final initial = await scan(sources.take(3));
      expect((await initial.commit(repo)).added, 3);
      final b = (await books()).first;
      await repo.saveProgress(b.id, 'saved', .64);
      final rest = await scan(sources);
      expect(rest.existingCount(rest.groups.single.detected), 3);
      expect(rest.items, hasLength(23));
      final report = await rest.commit(repo);
      expect(report.added, 23);
      expect(report.skipped, 3);
      expect(await edits(), isEmpty);
      final model = LibraryModel(repo);
      addTearDown(model.dispose);
      await model.initialize();
      expect(model.entries.single.all, hasLength(26));
      expect(model.continuing?.lastLocation, 'saved');
      expect(model.continuing?.progress, .64);
      expect(model.mode, ShelfMode.series);
      final originalIndex = model.index;
      model.books = [for (final b in model.books) b.copyWith(progress: .75)];
      expect(model.index, same(originalIndex));
      expect(model.entries.single.progress, .75);
    },
  );
  test(
    'mixed files and conflicts are isolated; explicit exclusions survive',
    () async {
      final origin = SeriesKey('Harbor', 'Writer');
      final one = await source('Harbor 第1集', series: 'Harbor');
      final other = await source('Cloud 01', series: 'Cloud');
      final unknown = await source('Solo');
      final plan = await scan([
        one,
        one,
        other,
        unknown,
        (name: 'bad', path: null),
      ], origin: origin);
      expect(plan.groups, hasLength(3));
      expect(plan.invalid, ['bad']);
      expect(plan.skipped, hasLength(1));
      expect(plan.canImport, isFalse);
      await expectLater(plan.commit(repo), throwsStateError);
      expect(await books(), isEmpty);
      final renamed = SeriesKey('Clouds', 'Editor');
      plan.choose(plan.groups[1], SeriesChoice.manual(renamed));
      expect(plan.canImport, isFalse);
      plan.choose(plan.groups[2], const SeriesChoice.standalone());
      expect(plan.destination(plan.groups.first), origin);
      expect(plan.canImport, isTrue);
      final result = await plan.commit(repo);
      expect(result.added, 3);
      expect(result.failures, ['bad']);
      final saved = await books();
      final idx = SeriesIndex.build(saved.map(describeBook), await edits());
      expect(
        idx.books[plan.groups[2].items.first.book.id]?.source,
        SeriesSource.excluded,
      );
      final cloud = saved.singleWhere((b) => b.series == 'Cloud');
      expect(idx.books[cloud.id]?.key, renamed);
      expect(
        filterBooks(saved, [], [], query: 'Clouds', index: idx).single.id,
        cloud.id,
      );
      await repo.edit(
        cloud,
        title: cloud.title,
        author: cloud.author,
        collections: {},
      );
      expect((await edits()).containsKey(cloud.id), isFalse);
      expect(
        (await books()).singleWhere((b) => b.id == cloud.id).series,
        'Cloud',
      );
    },
  );

  test(
    'a marked volume cannot silently duplicate a previously inferred number',
    () async {
      final first = await scan([await source('Day第一集')]);
      expect((await first.commit(repo)).added, 1);
      final other = await scan([await source('Day 第０１冊')]);
      final group = other.groups.single;
      expect(other.existingCount(other.destination(group)), 1);
      expect(other.conflicts(group), isTrue);
      expect(other.canImport, isFalse);
      await expectLater(other.commit(repo), throwsStateError);
      expect(await books(), hasLength(1));
      group.keepConflicts = true;
      expect((await other.commit(repo)).added, 1);
      expect(await edits(), isEmpty);
    },
  );

  test(
    'same number requires acknowledgement and file changes invalidate preview',
    () async {
      final p = await scan([
        await source('Day 第1集', series: 'Day'),
        await source('Day 第一集', series: 'Day'),
      ]);
      expect(p.canImport, isFalse);
      expect(p.conflicts(p.groups.single), isTrue);
      p.groups.single.keepConflicts = true;
      expect((await p.commit(repo)).added, 2);
      final changing = await source('New');
      final plan = await scan([changing]);
      await epubFixture(temp, name: changing.name, title: 'Replaced');
      expect((await plan.commit(repo)).failures, ['New']);
      expect(await books(), hasLength(2));
    },
  );

  test(
    'saved mode is independent of sort and grid; unknown mode defaults to series',
    () async {
      await repo.savePreference('shelfMode', 'unknown');
      final first = LibraryModel(repo);
      await first.initialize();
      expect(first.mode, ShelfMode.series);
      await first.setMode(ShelfMode.books);
      await first.setSort(LibrarySort.title);
      await first.toggleView();
      first.dispose();
      final reopened = LibraryModel(repo);
      addTearDown(reopened.dispose);
      await reopened.initialize();
      expect(reopened.mode, ShelfMode.books);
      expect(reopened.sort, LibrarySort.title);
      expect(reopened.grid, isFalse);
    },
  );
  test(
    'manual volume can be cleared and opt-out can be reset across reopens',
    () async {
      final file = File('${temp.path}/library.sqlite');
      await db.close();
      db = LibraryDatabase(NativeDatabase(file));
      repo = LibraryRepository(db, repo.directory);
      final f = await epubFixture(temp, title: 'Harbor 第2集', series: 'Harbor');
      final b = (await repo.importBook(f))!;
      final key = SeriesKey('Harbor', 'Writer');
      Future<void> save(SeriesOverride? change) => repo.edit(
        b,
        title: b.title,
        author: b.author,
        correction: change,
        collections: {},
      );
      Future<SeriesInfo> reopen() async {
        await db.close();
        db = LibraryDatabase(NativeDatabase(file));
        repo = LibraryRepository(db, repo.directory);
        return SeriesIndex.build(
          (await books()).map(describeBook),
          await edits(),
        ).books[b.id]!;
      }

      await save(key.assign(b.id, volume: 7));
      expect((await reopen()).volume, 7);
      await save(key.assign(b.id));
      expect((await reopen()).volume, 2);
      await save(excludeBook(b.id));
      expect((await reopen()).source, SeriesSource.excluded);
      await save(null);
      expect((await reopen()).source, SeriesSource.metadata);
      expect((await books()).single, b);
    },
  );
  test(
    'only an explicit opt-out prevents grouping when more volumes arrive',
    () async {
      final one = await source('Morning 01');
      final first = await scan([one]);
      expect(first.destination(first.groups.single), isNull);
      await first.commit(repo);
      final excluded = await scan([await source('Morning 02')]);
      expect(
        excluded.destination(excluded.groups.single),
        SeriesKey('Morning', 'Writer'),
      );
      excluded.choose(excluded.groups.single, const SeriesChoice.standalone());
      await excluded.commit(repo);
      await (await scan([await source('Morning 03')])).commit(repo);
      final rows = await books();
      final index = SeriesIndex.build(rows.map(describeBook), await edits());
      final series = index.members.values.single;
      expect(series, hasLength(2));
      expect(series, contains(first.items.single.book.id));
      expect(series, isNot(contains(excluded.items.single.book.id)));
      final optOut = rows.singleWhere(
        (b) => b.id == excluded.items.single.book.id,
      );
      await repo.edit(
        optOut,
        title: optOut.title,
        author: optOut.author,
        collections: {},
      );
      expect(
        SeriesIndex.build(
          rows.map(describeBook),
          await edits(),
        ).members.values.single,
        hasLength(3),
      );
    },
  );

  test(
    'different author with a matching series name requires a target decision',
    () async {
      final target = SeriesKey('Day', 'Ada');
      final plan = await scan([
        await source('Day 第3卷', author: 'Lin', series: 'Day'),
      ], origin: target);
      expect(plan.canImport, isFalse);
      plan.choose(plan.groups.single, SeriesChoice.manual(target));
      expect(plan.canImport, isTrue);
      await plan.commit(repo);
      final saved = await books();
      expect(saved.single.author, 'Lin');
      expect(
        SeriesIndex.build(
          saved.map(describeBook),
          await edits(),
        ).members.keys.single,
        target,
      );
    },
  );
}
