import 'package:e_viewer_core/src/data/library_database.dart';
import 'package:e_viewer_core/src/data/library_repository.dart';
import 'package:e_viewer_core/src/series/series_index.dart';
import 'package:e_viewer_core/src/series/shelf_entries.dart';
import 'package:flutter_test/flutter_test.dart';

SeriesBook book(
  String title, {
  String author = 'Writer',
  String series = '',
  String? id,
}) => (
  id: id ?? title,
  title: title,
  author: author,
  series: series,
  titleFromFile: false,
  position: null,
  filename: null,
);

void main() {
  test('single-book suggestion is local to the explicitly selected target', () {
    final key = SeriesKey('North Star 海圖', 'A, B');
    final single = book('north　Star   -Arc- 星  光〈上〉', series: key.name);
    expect(SeriesIndex.build([single], {}).suggestions, isEmpty);
    final manual = SeriesIndex.build(
      [single],
      {single.id: key.assign(single.id)},
    );
    expect(manual.books[single.id]!.position, unnumbered);
    expect(manual.suggestions[single.id]?.hint.value, extra('-Arc- 星  光〈上〉'));
    expect(manual.suggestions[single.id]?.cut, 'north　Star');
    for (final bad in [
      'North Star 2025',
      'North Star 〈上〉',
      'North Star --',
      'North Star 第0卷',
      'North Star 3.1',
      'North Star 01',
      'North Star 海圖',
      'North Star 海圖 第03卷',
    ]) {
      final index = SeriesIndex.build([book(bad)], {bad: key.assign(bad)});
      expect(index.suggestions[bad], isNull, reason: bad);
    }
    final word = book('星港市 夜航');
    final other = SeriesKey('星港 航海紀事', 'A');
    expect(
      SeriesIndex.build([word], {word.id: other.assign(word.id)}).suggestions,
      isEmpty,
    );
  });

  test('text is not evidence, even a previously recognised word', () {
    for (final tail in ['After', 'Before', '外傳', '特典', '番外', '-arc- 秋日']) {
      final title = '星港 $tail';
      expect(parseSeriesName(title), isNull);
      expect(
        SeriesIndex.build([book(title)], {}).books[title]!.position,
        unnumbered,
      );
      final known = SeriesIndex.build([book(title), book('星港第一集')], {});
      expect(known.books[title]!.position, extra(tail));
    }
  });

  test('longest exact series wins and normalized matching keeps the label', () {
    const title = 'STAR　 port   -Arc-　Moon  ３〈上〉';
    final long = SeriesKey('Star Port', 'Writer');
    final rows = [
      book('Star 第1集'),
      book('Star Port 第1集'),
      book(title),
      book('Star Port 星光之下'),
      book('Star Port Sky', author: 'Other'),
      book('Star Port Upper', author: ''),
    ];
    final index = SeriesIndex.build(rows, {});
    expect(index.members[long], ['Star Port 第1集', title, 'Star Port 星光之下']);
    expect(index.books[title]!.position, extra('-Arc-　Moon  ３〈上〉'));
    expect(index.books['Star Port Sky']!.key, isNull);
    expect(index.books['Star Port Upper']!.key, isNull);
  });

  test('unknown, excluded and invalid positions do not become extras', () {
    final invalid = [
      '港市 夜航',
      '港 2025',
      '港 〈上〉',
      '港 (中)',
      '港 ？！',
      '港 第0卷',
      '港 2.1',
      '港 Vol.0',
      '港 ⅢⅠⅠ',
      '港 01',
      '港 00',
      '港01',
    ];
    final key = SeriesKey('港', 'Writer');
    final index = SeriesIndex.build(
      [
        book('港第一集'),
        for (final title in invalid) book(title),
        book('港 不變'),
        book('港 未定'),
        book('港 編輯'),
        book('港 另冊'),
      ],
      {
        '港 不變': excludeBook('港 不變'),
        '港 未定': key.assign('港 未定', position: unnumbered),
        '港 編輯': key.assign('港 編輯', position: extra('改名')),
        '港 另冊': key.assign('港 另冊'),
      },
    );
    for (final title in invalid) {
      expect(index.books[title]!.position.isExtra, isFalse, reason: title);
    }
    expect(index.books['港 不變']!.key, isNull);
    expect(index.books['港 未定']!.position, unnumbered);
    expect(index.books['港 編輯']!.position, extra('改名'));
    expect(index.books['港 另冊']!.position, extra('另冊'));
  });

  test('bracketed parts sort together without stripping ordinary endings', () {
    final labels = ['燈塔〈上〉', '燈塔（中）', '燈塔(下)'];
    final sorted = labels.reversed.map(extra).toList()
      ..sort((a, b) => a.compare(b));
    expect(sorted, labels.map(extra));
    expect(extra('燈塔(下)').compare(extra('燈塔〈下〉')), 0);
    expect(extra('星光之下').compare(extra('星光之〈下〉')), isNot(0));
    expect(extra('燈塔(上〉').compare(extra('燈塔（上）')), isNot(0));
  });

  test('stored text remains readable and shelf filters keep part order', () {
    final rows = [
      for (final part in ['下', '上'])
        LocalBook(
          id: part,
          title: 'Entry $part',
          author: 'A',
          series: 'Ocean',
          filenameSeries: 'Ocean',
          filenameKind: part == '上' ? 'special' : 'custom',
          filenameLabel: 'Day〈$part〉',
          filePath: 'hash.epub',
          contentHash: part,
          byteSize: 42,
          progress: 0,
          importedAt: DateTime(2026),
        ),
    ];
    final index = SeriesIndex.build(rows.map(describeBook), {});
    final entry = shelfEntries(
      index,
      {for (final b in rows) b.id: b},
      [rows.first],
      ShelfMode.series,
      LibrarySort.title,
    ).single;
    expect(entry.all.map((b) => b.id), ['上', '下']);
    expect(entry.matches.single.id, '下');
    expect(index.books['下']!.position, extra('Day〈下〉'));
  });

  test('Chinese numbering, reversed input, normalized spaces and case', () {
    const numbers = [
      '一',
      '二',
      '三',
      '四',
      '五',
      '六',
      '七',
      '八',
      '九',
      '十',
      '十一',
      '十二',
      '十三',
      '十四',
      '十五',
      '十六',
      '十七',
      '十八',
      '十九',
      '二十',
      '二十一',
      '二十二',
      '二十三',
      '二十四',
      '二十五',
      '二十六',
    ];
    final rows = [for (final n in numbers) book('海港紀事　 第$n集')];
    final index = SeriesIndex.build(rows.reversed, {});
    expect(index.members.values.single, rows.map((r) => r.id));
    expect(
      index.members.values.single.map((id) => index.books[id]!.volume),
      List.generate(26, (i) => i + 1),
    );
    final mixed = SeriesIndex.build([
      book('Sky 第１２冊'),
      book('sky 第03卷'),
      book('SKY Vol.2'),
    ], {});
    expect(mixed.members.values.single, ['SKY Vol.2', 'sky 第03卷', 'Sky 第１２冊']);
  });

  test('one marked volume is enough, with or without spaces', () {
    final key = SeriesKey('海港紀事', 'Writer');
    for (final entry in {
      '海港紀事第一集': 1,
      '海港紀事 第一集': 1,
      '海港紀事　第一集': 1,
      '海港紀事   第一集': 1,
      '海港紀事第０１卷': 1,
      '海港紀事第十二冊': 12,
      '海港紀事Vol.1': 1,
      '海港紀事 Vol. 1': 1,
    }.entries) {
      final index = SeriesIndex.build([book(entry.key)], {});
      expect(index.books[entry.key], (
        key: key,
        position: numbered(entry.value),
        source: SeriesSource.title,
      ), reason: entry.key);
      expect(index.members[key], [entry.key]);
    }
  });

  test('only bare numbers need matching evidence; reject ambiguous titles', () {
    final index = SeriesIndex.build([
      book('Sky 01'),
      book('Sky 02'),
      book('Wind 01'),
      book('Wind 第二集'),
      book('星圖01'),
      book('星圖02'),
      book('海港紀事第一集 番外'),
      book('City 2024'),
      book('City 2025'),
      book('1984'),
      book('Solo7'),
      book('Sky 03', author: 'Another'),
      book('Fog 第一集', author: ''),
      book('Fog 第二集', author: ''),
      book('Land 第1集'),
      book('Land 第一集'),
      book('第1集'),
      book('第2集'),
    ], {});
    expect(index.members, {
      SeriesKey('Sky', 'Writer'): ['Sky 01', 'Sky 02'],
      SeriesKey('Wind', 'Writer'): ['Wind 第二集'],
      SeriesKey('Land', 'Writer'): ['Land 第1集', 'Land 第一集'],
    });
    expect(index.duplicates, {'Land 第1集', 'Land 第一集'});
  });

  test(
    'explicit membership supports bare numbers only for the same author',
    () {
      final key = SeriesKey('星圖', 'Writer');
      for (final manual in [false, true]) {
        final index = SeriesIndex.build(
          [
            book('星圖 01'),
            book('星圖 02', author: 'Other'),
            book('星圖第三冊', author: 'Other'),
            book('附錄', series: manual ? '' : '星圖'),
          ],
          {if (manual) '附錄': key.assign('附錄')},
        );
        expect(index.members[key], ['星圖 01', '附錄']);
        expect(index.members[SeriesKey('星圖', 'Other')], ['星圖第三冊']);
        expect(index.books['星圖 02']!.key, isNull);
      }
    },
  );

  test(
    'manual target overrides metadata, exclusions and ties are deterministic',
    () {
      final key = SeriesKey('Harbor', 'Writer');
      final rows = [
        book('Sky 第1集', series: 'Harbor'),
        book('Harbor 第1集'),
        book('Special', series: 'Harbor'),
        book('Harbor 第2集'),
        book('Cross', series: 'Else', author: 'Another'),
      ];
      final index = SeriesIndex.build(rows, {
        'Cross': key.assign('Cross', volume: 3),
        'Harbor 第2集': excludeBook('Harbor 第2集'),
      });
      expect(index.members[key], ['Harbor 第1集', 'Sky 第1集', 'Cross', 'Special']);
      expect(index.duplicates, {'Harbor 第1集', 'Sky 第1集'});
      expect(index.books['Harbor 第2集']!.key, isNull);
      expect(SeriesIndex.build(rows, {}).members[key], contains('Harbor 第2集'));
    },
  );
  test(
    'filter after grouping; multiple memberships never duplicate a book',
    () {
      final library = {
        for (var i = 1; i <= 27; i++)
          '$i': LocalBook(
            id: '$i',
            title: i == 27 ? 'Solo' : 'Day 第$i集',
            author: 'Author',
            series: '',
            filePath: '$i.epub',
            contentHash: '$i',
            byteSize: 42,
            importedAt: DateTime(2026, 1, i),
            progress: i == 12 ? .4 : 0,
            lastReadAt: i == 12 ? DateTime(2026) : null,
            completedAt: i == 1 ? DateTime(2026) : null,
          ),
      };
      final all = library.values.toList();
      final idx = SeriesIndex.build(all.map(describeBook), {});
      final entries = shelfEntries(
        idx,
        library,
        all,
        ShelfMode.series,
        LibrarySort.title,
      );
      expect(entries, hasLength(2));
      expect(entries.first.finished, 1);
      expect(mostRecentUnfinished(entries.first.matches)?.id, '12');
      expect(
        shelfEntries(idx, library, all, ShelfMode.books, LibrarySort.title),
        hasLength(27),
      );
      final memberships = [
        for (final id in [1, 2])
          LibraryCollectionBook(bookId: '12', collectionId: id),
      ];
      final matches = filterBooks(
        all,
        [],
        memberships,
        index: idx,
        filter: ReadingFilter.reading,
        collection: 1,
        query: '第12',
      );
      final entry = shelfEntries(
        idx,
        library,
        matches,
        ShelfMode.collections,
        LibrarySort.recent,
      ).single;
      expect(entry.matches.single.id, '12');
      expect(entry.all, hasLength(26));
      expect(
        filterBooks(all, [], memberships, unclassified: true),
        hasLength(26),
      );
    },
  );
}
