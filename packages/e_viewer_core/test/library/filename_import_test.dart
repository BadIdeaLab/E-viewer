import 'dart:io';
import 'package:drift/native.dart';
import 'package:e_viewer_core/src/data/library_database.dart';
import 'package:e_viewer_core/src/data/library_repository.dart';
import 'package:e_viewer_core/src/data/epub_metadata.dart';
import 'package:e_viewer_core/src/series/import_plan.dart';
import 'package:e_viewer_core/src/series/series_index.dart';
import 'package:flutter_test/flutter_test.dart';
import 'library_fixture.dart';

void main() {
  late Directory dir;
  late LibraryDatabase db;
  late LibraryRepository repo;
  void open() {
    db = LibraryDatabase(NativeDatabase(File('${dir.path}/shelf.sqlite')));
    repo = LibraryRepository(db, Directory('${dir.path}/files'));
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('filename_import_');
    open();
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  var idx = 0;
  Future<ImportSource> source(
    String name,
    String title, {
    String author = 'A',
    String series = '',
    String meta = '',
    bool hasTitle = true,
  }) async {
    final file = await epubFixture(
      dir,
      name: 'cached${idx++}.epub',
      title: title,
      author: author,
      series: series,
      cover: false,
      metadata: meta,
      hasTitle: hasTitle,
    );
    return (name: '$name.epub', path: file.path);
  }

  Future<List<LocalBook>> books() => db.select(db.localBooks).get();
  Future<Map<String, SeriesOverride>> edits() async => {
    for (final e in await db.select(db.seriesOverrides).get()) e.bookId: e,
  };
  Future<ImportPlan> scan(
    List<ImportSource> files, {
    SeriesKey? origin,
  }) async =>
      ImportPlan.scan(files, await books(), await edits(), origin: origin);
  Future<SeriesIndex> index() async =>
      SeriesIndex.build((await books()).map(describeBook), await edits());
  final key = SeriesKey('海港紀事', 'A');

  test(
    'mixed scripts and authors require consent; group survives reopening',
    () async {
      final files = [
        await source(
          '海港紀事 03',
          'Harbor Ⅲ ～海港～',
          meta:
              '<meta property="belongs-to-collection" id="a">Harbor</meta><meta refines="#a" property="group-position">Ⅲ</meta>',
        ),
        await source('海港紀事 06', 'Harbor VI 海港'),
        await source('海港紀事 07', 'Harbor VII 海港'),
        await source('海港紀事 08', '港の物語 VIII 星', author: ''),
        await source('海港紀事 09', '港の物語 IX 月', author: 'B'),
        await source('海港紀事 After', 'Harbor IV -after-'),
      ];
      final plan = await scan(files.reversed.toList());
      final g = plan.groups.single;
      expect(g.suggested, key);
      expect(g.issues, containsAll([ReviewIssue.source, ReviewIssue.author]));
      expect(plan.canImport, isFalse);
      expect(await books(), isEmpty);
      plan.choose(g, SeriesChoice.manual(key));
      expect(plan.canImport, isTrue);
      final ids = plan.groups.single.items.map((i) => i.id).toList();
      expect(ids.map((id) => plan.preview.books[id]!.position.label), [
        '03',
        '06',
        '07',
        '08',
        '09',
        'After',
      ]);
      expect((await plan.commit(repo)).added, 6);
      await repo.saveProgress(ids.first, 'pos', .45);
      await db.close();
      open();
      final restored = await index();
      expect(restored.members[key], ids);
      expect(restored.books[ids.last]!.position, extra('After'));
      expect(restored.books[ids.first]!.position.label, '03');
      expect(
        (await books()).singleWhere((b) => b.id == ids[3]).author,
        isEmpty,
      );
      expect(
        (await books()).singleWhere((b) => b.id == ids.first).series,
        'Harbor',
      );
      expect((await scan(files)).skipped, hasLength(6));
      final next = await scan([
        await source('海港紀事 Before', 'Bonus'),
      ], origin: key);
      expect(next.canImport, isTrue);
      await next.commit(repo);
      final custom = await scan([await source('海港紀事 燈塔之夜', 'Lanterns')]);
      expect(custom.groups.single.issues, isEmpty);
      expect(custom.groups.single.choice?.automatic, isTrue);
      await custom.commit(repo);
      final updated = await index();
      expect(
        updated.members[key]!.map((id) => updated.books[id]!.position.label),
        ['03', '06', '07', '08', '09', 'After', 'Before', '燈塔之夜'],
      );
      expect(
        (await books()).singleWhere((b) => b.id == ids.first).lastLocation,
        'pos',
      );
    },
  );

  test(
    'matching numbers with different series names still need review',
    () async {
      final plan = await scan([
        await source('海港紀事 10', 'Book 10'),
        await source('海港紀事 02', 'Harbor Lights'),
      ]);
      final group = plan.groups.single;
      expect(group.suggested, key);
      expect(group.issues, contains(ReviewIssue.source));
      expect(plan.canImport, isFalse);
      await expectLater(plan.commit(repo), throwsStateError);
      expect(await books(), isEmpty);
      plan.choose(group, SeriesChoice.manual(key));
      expect(plan.canImport, isTrue);
      expect((await plan.commit(repo)).added, 2);
      final saved = await index();
      expect(saved.members[key]!.map((id) => saved.books[id]!.volume), [2, 10]);
    },
  );

  test(
    'filename evidence survives no title, source switch and numeric sorting',
    () async {
      final files = [
        await source('海港紀事 10', 'Lighthouse'),
        await source('海港紀事 02', 'Harbor Lights'),
        await source('海港紀事 01', 'Ignored', hasTitle: false),
        await source('海港紀事 新篇 01', 'Another'),
      ];
      final p = await scan(files);
      expect(p.groups, hasLength(2));
      expect(p.groups.first.items, hasLength(3));
      expect(p.destination(p.groups.last), isNull);
      p.changeMode(Detection.metadata, group: p.groups.first);
      expect(p.groups.every((g) => p.destination(g) == null), isTrue);
      p.changeMode(Detection.automatic);
      expect(p.canImport, isTrue);
      await p.commit(repo);
      expect(await edits(), isEmpty);
      await db.close();
      open();
      final saved = await index();
      expect(saved.members[key]!.map((id) => saved.books[id]!.position.label), [
        '01',
        '02',
        '10',
      ]);
      expect(
        (await books()).singleWhere((b) => b.titleFromFile == true).title,
        '海港紀事 01',
      );
      expect(
        (await books()).every((b) => !b.filePath.contains('cached')),
        isTrue,
      );
    },
  );

  test(
    'EPUB positions use matching links, not document order, and flag ambiguous metadata',
    () async {
      final f = await source(
        'Other',
        'Test',
        meta: '''
      <meta property="belongs-to-collection" id="p">Publisher</meta>
      <meta refines="#p" property="group-position">27</meta>
      <meta refines="#s" property="group-position">Ⅷ</meta>
      <meta property="belongs-to-collection" id="s">Harbor</meta>
      <meta refines="#s" property="collection-type">series</meta>''',
      );
      final epub = inspectEpub(f.path!);
      expect(epub.series, 'Harbor');
      expect(epub.position, 'Ⅷ');
      final p = await scan([f]);
      expect(p.preview.books.values.single.volume, 8);
      final broken = await scan([
        await source(
          'Bad',
          'Test',
          meta: '''
      <meta property="belongs-to-collection" id="p">One</meta>
      <meta property="belongs-to-collection" id="s">Two</meta>
      <meta refines="#other" property="group-position">9</meta>''',
        ),
      ]);
      expect(broken.canImport, isFalse);
      expect(broken.items.single.warning, contains('Two'));
      expect(broken.preview.books.values.single.volume, isNull);
      final parts = await scan([
        await source(
          'Parts',
          'Test',
          series: 'Harbor',
          meta: '<meta name="calibre:series_index" content="2.1"/>',
        ),
      ]);
      expect(parts.canImport, isFalse);
      expect(parts.preview.books.values.single.volume, isNull);
      final whole = await scan([
        await source(
          'Whole',
          'Test',
          series: 'Harbor',
          meta: '<meta name="calibre:series_index" content="2.0"/>',
        ),
      ]);
      expect(whole.preview.books.values.single.volume, 2);
    },
  );

  test(
    'numeric and named duplicates require separate review after changes',
    () async {
      final p = await scan([
        await source('海港紀事 01', 'Title one'),
        await source('海港紀事 02', 'Title two'),
        await source('海港紀事 Ⅰ', 'Roman'),
        await source('海港紀事 After', 'Appendix'),
        await source('海港紀事 after', 'Second appendix'),
      ]);
      expect(p.preview.duplicates, hasLength(4));
      expect(p.canImport, isFalse);
      p.groups.single.keepConflicts = true;
      expect(p.canImport, isTrue);
      p.setPosition(p.items.last, extra('Later'));
      expect(p.canImport, isFalse);
      p.omit(p.items[2], true);
      expect(p.canImport, isTrue);
      expect((await p.commit(repo)).added, 4);
      final saved = await index();
      expect(saved.books[p.items.last.id]!.position, extra('Later'));
      expect(saved.duplicates, isEmpty);
    },
  );

  test('ambiguous text is never sufficient to create a series', () {
    for (final token in [
      '1984',
      'City 2025',
      '海港01',
      'Before Dawn',
      'After',
      'Sky I',
      'Sky IIX',
      'Sky MIXED',
      'Sky IX nights',
    ]) {
      expect(parseSeriesName(token), isNull, reason: token);
    }
    expect(embeddedRoman('Harbor VIII sky', series: 'Other'), isNull);
    expect(embeddedRoman('Harbor VIII sky', series: 'Harbor')!.value.number, 8);
    expect(parseSeriesName('Harbor VI')!.value.number, 6);
    expect(parseSeriesName('Harbor Ⅶ')!.value.number, 7);
  });

  test(
    'manual decisions stay on their own file across source changes and reopening',
    () async {
      final files = [
        await source('海港紀事 01', 'Sunrise'),
        await source('海港紀事 02', 'Meadow'),
        await source('海港紀事 03', 'Forest'),
      ];
      final p = await scan(files);
      p.changeMode(Detection.manual);
      expect(p.canImport, isFalse);
      final first = p.items.first;
      p.assign([first, p.items[1]], SeriesChoice.manual(key));
      p.assign([p.items.last], const SeriesChoice.standalone());
      p.setPosition(first, unnumbered);
      p.setPosition(p.items[1], extra('夜航'));
      p.changeMode(Detection.filename);
      expect(p.canImport, isTrue);
      expect(p.preview.books[first.id]!.position, unnumbered);
      expect(p.preview.books[p.items.last.id]!.source, SeriesSource.excluded);
      expect((await p.commit(repo)).added, 3);
      await db.close();
      open();
      final saved = await index();
      expect(saved.members[key], [p.items[1].id, first.id]);
      expect(saved.books[first.id]!.position, unnumbered);
      expect(saved.books[p.items[1].id]!.position, extra('夜航'));
      final b = (await books()).singleWhere((b) => b.id == first.id);
      await repo.edit(b, title: b.title, author: b.author, collections: {});
      final reset = await index();
      expect(reset.books[first.id]!.position, numbered(1, '01'));
      expect(reset.books[p.items[1].id]!.position, extra('夜航'));
      expect(reset.books[p.items.last.id]!.source, SeriesSource.excluded);
    },
  );

  test('same contents cannot corroborate a lone numbered file', () async {
    final first = await source('海港紀事 01', 'Moon');
    final p = await scan([first, (name: '海港紀事 02.epub', path: first.path)]);
    expect(p.skipped, hasLength(1));
    expect(p.destination(p.groups.single), isNull);
    p.changeMode(Detection.filename);
    expect(p.destination(p.groups.single), key);
    expect((await p.commit(repo)).added, 1);
    await db.close();
    open();
    expect((await index()).members[key], [p.items.single.id]);
  });

  test(
    'arbitrary extras and split volumes import without manual overrides',
    () async {
      final labels = [
        '01',
        '02',
        '10',
        '-arch- 星  海〈上〉',
        '-arch- 星  海（中）',
        '-arch- 星  海(下)',
        '夜航',
      ];
      final files = [
        for (final n in labels.reversed) await source('海港紀事 $n', 'Book-$n'),
      ];
      final p = await scan(files);
      expect(p.groups.single.choice?.automatic, isTrue);
      expect(p.canImport, isTrue);
      expect(p.preview.duplicates, isEmpty);
      expect(
        p.groups.single.items.map((i) => p.preview.books[i.id]!.position.label),
        labels,
      );
      await p.commit(repo);
      expect(await edits(), isEmpty);
      await db.close();
      open();
      final saved = await index();
      expect(
        saved.members[key]!.map((i) => saved.books[i]!.position.label),
        labels,
      );
      final duplicate = await scan([
        await source('海港紀事 -arch- 星 海(上)', 'other edition'),
      ]);
      expect(duplicate.canImport, isFalse);
      expect(duplicate.preview.duplicates, hasLength(2));
    },
  );

  test(
    'short shared prefix suggests the complete pair only after corroboration',
    () async {
      final first = await source('星港 新篇 01', 'One');
      final second = await source('星港 新篇 02', 'Two');
      final top = await source('星港 -arc- 日出〈上〉', '星港 -arc- 日出〈上〉');
      final end = await source('星港 -arc- 日出〈下〉', '星港 -arc- 日出〈下〉');
      final target = SeriesKey('星港 新篇', 'A');
      final alone = await scan([end, top]);
      expect(alone.groups.every((g) => g.suggested == null), isTrue);
      final p = await scan([end, first, top, second]);
      expect(p.canImport, isFalse);
      final g = p.groups.singleWhere((g) => g.pending);
      expect(g.suggested, target);
      expect(g.issues, contains(ReviewIssue.custom));
      expect(g.items.map((i) => p.preview.books[i.id]!.position.label), [
        '-arc- 日出〈上〉',
        '-arc- 日出〈下〉',
      ]);
      p.choose(g, SeriesChoice.manual(target));
      expect(p.canImport, isTrue);
      await p.commit(repo);
      await db.close();
      open();
      final saved = await index();
      expect(saved.members.keys, [target]);
      expect(
        saved.members[target]!.map((id) => saved.books[id]!.position.label),
        ['01', '02', '-arc- 日出〈上〉', '-arc- 日出〈下〉'],
      );
      expect(await edits(), hasLength(2));
    },
  );

  test(
    'source choice and explicit edits are stable across review and reopen',
    () async {
      final p = await scan([
        await source('海港紀事 01', '海港紀事第一集', series: key.name),
        await source('海港紀事 風', '海港紀事 雨'),
      ]);
      final item = p.items.last;
      expect(p.canImport, isFalse);
      expect(p.groups.single.issues, contains(ReviewIssue.position));
      p.changeMode(Detection.metadata);
      expect(p.preview.books[item.id]!.position, extra('雨'));
      p.changeMode(Detection.filename);
      expect(p.preview.books[item.id]!.position, extra('風'));
      p.setPosition(item, unnumbered);
      p.changeMode(Detection.automatic);
      expect(p.preview.books[item.id]!.position, unnumbered);
      expect(p.canImport, isTrue);
      await p.commit(repo);
      expect((await index()).books[item.id]!.position, unnumbered);
    },
  );

  test(
    'a second import completes a pair; a short prefix is not a global alias',
    () async {
      final main = await scan([await source('Port 海圖 第1集', 'Main')]);
      await main.commit(repo);
      final key = SeriesKey('Port 海圖', 'A');
      final lower = await scan([await source('Port 夜航〈下〉', 'Port 夜航〈下〉')]);
      expect(lower.groups.single.suggested, isNull);
      lower.choose(lower.groups.single, SeriesChoice.manual(key));
      await lower.commit(repo);
      final upper = await scan([await source('Port 夜航〈上〉', 'Port 夜航〈上〉')]);
      expect(upper.groups.single.pending, isTrue);
      expect(upper.groups.single.suggested, key);
      upper.choose(upper.groups.single, SeriesChoice.manual(key));
      await upper.commit(repo);
      final saved = await index();
      expect(saved.books[upper.items.single.id]!.position, extra('夜航〈上〉'));
      expect(saved.books[lower.items.single.id]!.position, extra('夜航〈下〉'));
      final other = await scan([await source('Port 航線 第2集', 'Other')]);
      await other.commit(repo);
      final both = await scan([
        for (final part in ['下', '上'])
          await source('Port 早晨〈$part〉', 'Port 早晨〈$part〉'),
      ]);
      expect(both.groups.every((g) => g.suggested == null), isTrue);
      both.assign(both.active, SeriesChoice.manual(key));
      expect(
        both.groups.single.items.map(
          (i) => both.preview.books[i.id]!.position.label,
        ),
        ['早晨〈上〉', '早晨〈下〉'],
      );
    },
  );

  test(
    'EPUB-only mode ignores display titles copied from a filename',
    () async {
      final main = await scan([await source('海港紀事第1集', 'Main')]);
      await main.commit(repo);
      final plan = await scan([
        await source('海港紀事 風', 'Ignored', hasTitle: false),
      ]);
      final id = plan.items.single.id;
      expect(plan.preview.books[id]!.position, extra('風'));
      plan.changeMode(Detection.metadata);
      expect(plan.destination(plan.groups.single), isNull);
      expect(plan.preview.books[id]!.position, unnumbered);
      await plan.commit(repo);
      expect((await index()).books[id]!.key, isNull);
    },
  );

  test(
    'switching to filename never fills an unknown label from the book',
    () async {
      final p = await scan([
        await source('Unknown', '海港紀事 海風', series: key.name),
      ]);
      p.changeMode(Detection.filename);
      expect(p.canImport, isFalse);
      p.choose(p.groups.single, SeriesChoice.manual(key));
      expect(p.preview.books[p.items.single.id]!.position, unnumbered);
      await p.commit(repo);
      expect((await index()).books[p.items.single.id]!.position, unnumbered);
    },
  );

  test(
    'confirming a target alone never replaces a known volume with a subtitle',
    () async {
      final p = await scan([
        await source('海港紀事 暮色', '海港紀事 第三集', series: key.name),
      ]);
      final id = p.items.single.id;
      expect(p.groups.single.issues, contains(ReviewIssue.position));
      expect(p.preview.books[id]!.volume, 3);
      p.choose(p.groups.single, SeriesChoice.manual(key));
      expect(p.preview.books[id]!.volume, 3);
      p.changeMode(Detection.filename);
      expect(p.preview.books[id]!.position, extra('暮色'));
      p.changeMode(Detection.automatic);
      await p.commit(repo);
      expect((await index()).books[id]!.volume, 3);
    },
  );

  test(
    'shorter titles use the confirmed batch author without splitting the series',
    () async {
      final p = await scan([
        await source('Port New 01', 'Chapter One'),
        await source('Port New 02', 'Chapter Two', author: 'B'),
        for (final part in ['上', '下'])
          await source('Port Star〈$part〉', 'Port Star〈$part〉', author: 'C'),
      ]);
      final chosen = SeriesKey('Port New', 'B');
      final main = p.groups.firstWhere(
        (g) => !g.issues.contains(ReviewIssue.custom),
      );
      p.choose(main, SeriesChoice.manual(chosen));
      final extras = p.groups.singleWhere((g) => g.pending);
      expect(extras.suggested, chosen);
      expect(extras.issues, contains(ReviewIssue.author));
      p.choose(extras, SeriesChoice.manual(extras.suggested!));
      expect(p.canImport, isTrue);
      await p.commit(repo);
      expect((await index()).members[chosen], hasLength(4));
    },
  );

  test(
    'single extra needs explicit choice, not a series page or a sibling',
    () async {
      final target = SeriesKey('North Star 航海紀事', 'A, B');
      const label = '-Arc- 燈  塔〈上〉';
      final p = await scan([
        await source('North　STAR   $label', 'North Star $label'),
      ], origin: target);
      final item = p.items.single;
      expect(item.suggestion, isNull);
      expect(p.canImport, isFalse);
      p.choose(p.groups.single, SeriesChoice.manual(target));
      expect(p.canImport, isTrue);
      expect(item.suggestion?.cut, 'North　STAR');
      expect(p.preview.books[item.id]!.position, extra(label));
      expect(await books(), isEmpty);
      await p.commit(repo);
      await db.close();
      open();
      final saved = await index();
      expect(saved.members.keys, [target]);
      expect(saved.books[item.id]!.position, extra(label));
      expect((await books()).single.author, 'A');
      expect((await books()).single.title, 'North Star $label');
    },
  );

  test(
    'changing target clears only provisional text for a single book',
    () async {
      final p = await scan([await source('Port 月光', 'Other')]);
      final item = p.items.single;
      void choose(String name) =>
          p.assign([item], SeriesChoice.manual(SeriesKey(name, 'B')));
      choose('Port Stars');
      expect(p.preview.books[item.id]!.position, extra('月光'));
      choose('City Stars');
      expect(item.suggestion, isNull);
      expect(p.preview.books[item.id]!.position, unnumbered);
      p.setPosition(item, extra('My label'));
      choose('Port Stars');
      expect(p.preview.books[item.id]!.position, extra('My label'));
      p.setPosition(item, unnumbered);
      expect(p.preview.books[item.id]!.position, unnumbered);
      p.setPosition(item, null);
      p.assign([item], const SeriesChoice.auto());
      expect(p.preview.books[item.id]!.key, isNull);
      expect(item.suggestion, isNull);
    },
  );

  test(
    'manual series choice does not decide between different extra titles',
    () async {
      final p = await scan([await source('North Star 風', 'North Star 雨')]);
      final item = p.items.single;
      final target = SeriesKey('North Star 海圖', 'A');
      p.choose(p.groups.single, SeriesChoice.manual(target));
      expect(p.groups.single.issues, contains(ReviewIssue.position));
      expect(p.canImport, isFalse);
      p.changeMode(Detection.filename);
      expect(p.canImport, isTrue);
      expect(p.preview.books[item.id]!.position, extra('風'));
      p.changeMode(Detection.metadata);
      expect(p.preview.books[item.id]!.position, extra('雨'));
      p.changeMode(Detection.automatic);
      p.setPosition(item, extra('Night'));
      expect(p.canImport, isTrue);
      await p.commit(repo);
      expect((await index()).books[item.id]!.position, extra('Night'));
    },
  );

  test('library changes prevent stale review from writing', () async {
    final p = await scan([await source('海港紀事 01', 'One')]);
    final later = await scan([await source('海港紀事 02', 'Two')]);
    await later.commit(repo);
    await expectLater(p.commit(repo), throwsA(isA<ReviewChanged>()));
    expect(await books(), hasLength(1));
  });
}
