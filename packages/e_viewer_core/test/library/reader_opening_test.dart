import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:e_viewer_core/src/data/library_database.dart';
import 'package:e_viewer_core/src/data/library_repository.dart';
import 'package:e_viewer_core/src/reader_preferences.dart';
import 'package:e_viewer_core/src/reader_session.dart';
import 'package:e_viewer_core/src/screens/library_reader_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Books extends Fake implements LibraryRepository {
  late final settings = Completer<String?>();
  final positions = <String?>[];

  @override
  Future<String?> preference(String name) => settings.future;

  @override
  File file(String relativePath) => File(relativePath);

  @override
  Future<void> saveProgress(String id, String? cfi, double progress) async {
    positions.add(cfi);
  }
}

class _Page extends Fake implements ReaderSession {
  late ValueChanged<String> send;
  late Color background;
  final commands = <String>[];
  bool closed = false;
  int touches = 0;

  @override
  String get bookPath => '/test/book.epub';

  @override
  Future<void> start({
    required File book,
    required Color paper,
    required ValueChanged<String> onMessage,
    required ValueChanged<String> log,
  }) async {
    send = onMessage;
    background = paper;
  }

  @override
  Widget buildView() => GestureDetector(
    key: const ValueKey('page'),
    onTap: () => touches++,
    child: const ColoredBox(color: Colors.white),
  );

  @override
  Future<void> runJavaScript(String script) async {
    commands.add(script);
  }

  @override
  Future<void> close() async {
    closed = true;
  }

  void emit(String type, {String? cfi}) => send(
    jsonEncode({
      'type': type,
      'fraction': 0.5,
      'cfi': cfi,
      'message': 'unavailable',
    }),
  );
}

void main() {
  const shelf = Color(0xff25262a);
  const paper = Color(0xff121212);
  final book = LocalBook(
    id: 'id',
    title: 'Example',
    author: '',
    series: '',
    filePath: 'test.epub',
    contentHash: 'fixture',
    byteSize: 1,
    importedAt: DateTime(2026),
    progress: .4,
    lastLocation: 'original',
  );
  late _Books books;
  late List<_Page> pages;

  setUp(() {
    books = _Books();
    pages = [];
  });

  Widget reader() => LibraryReaderScreen(
    book: book,
    repository: books,
    createSession: () {
      final page = _Page();
      pages.add(page);
      return page;
    },
  );

  Widget app({bool route = false}) => MaterialApp(
    theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: shelf),
    home: route
        ? Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute<void>(builder: (_) => reader())),
                child: const Text('Open'),
              ),
            ),
          )
        : reader(),
  );

  void finishSettings() => books.settings.complete(
    ReaderPreferences(activeTheme: ReaderTheme.dark).encode(),
  );

  Finder cover(Color color) =>
      find.byWidgetPredicate((w) => w is ColoredBox && w.color == color);

  testWidgets(
    'opening covers native view, suppresses chrome and temporary progress',
    (tester) async {
      await tester.pumpWidget(app());
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        shelf,
      );
      expect(cover(shelf), findsWidgets);
      expect(find.byType(Slider), findsNothing);
      expect(pages, isEmpty);
      finishSettings();
      await tester.pump();
      await tester.pump();
      final page = pages.single;
      expect(page.background, paper);
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        paper,
      );
      expect(cover(paper), findsOneWidget);
      page.emit('opened'); // stray, before the host page was ready
      page.emit('ready');
      page.emit('ready');
      expect(page.commands.single, contains('original'));
      expect(page.commands.single, contains('reader.apply'));
      page.emit('tap');
      page.emit('relocate', cfi: 'temporary');
      await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('page'))));
      await tester.pump(const Duration(seconds: 1));
      expect(page.touches, 0);
      expect(books.positions, isEmpty);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.byType(Slider), findsNothing);
      page.emit('opened');
      await tester.pump();
      expect(cover(paper), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(BackButton), findsNothing);
      await tester.tap(find.byKey(const ValueKey('page')));
      expect(page.touches, 1);
      page.emit('tap');
      page.emit('relocate', cfi: 'final');
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(Slider), findsOneWidget);
      expect(books.positions, ['final']);
    },
  );

  testWidgets('failure and retry reject stale opens, errors and progress', (
    tester,
  ) async {
    finishSettings();
    await tester.pumpWidget(app());
    await tester.pump();
    final first = pages.single;
    first.emit('ready');
    first.emit('error');
    first.emit('opened');
    await tester.pump();
    expect(find.text('Back to library'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump();
    expect(first.closed, isTrue);
    final second = pages[1];
    expect(second.commands, isEmpty);
    second.emit('ready');
    first.emit('opened');
    first.emit('error');
    await tester.pump();
    expect(cover(paper), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    second.emit('opened');
    first.emit('relocate', cfi: 'obsolete');
    await tester.pump(const Duration(seconds: 1));
    expect(cover(paper), findsNothing);
    expect(books.positions, isEmpty);
    expect(second.commands.single, contains('original'));
  });

  testWidgets(
    'timeout is actionable and late completion cannot uncover the book',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.pump(const Duration(seconds: 41));
      expect(find.text('Retry'), findsOneWidget);
      finishSettings();
      await tester.pump();
      expect(pages, isEmpty);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
      expect(pages, hasLength(1));
      pages.single.emit('ready');
      pages.single.emit('opened');
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Retry'), findsNothing);
    },
  );

  testWidgets('back during loading then reopen ignores the old page', (
    tester,
  ) async {
    finishSettings();
    await tester.pumpWidget(app(route: true));
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final first = pages.single;
    first.emit('ready');
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(first.closed, isTrue);
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    first.emit('opened');
    first.emit('relocate', cfi: 'obsolete');
    expect(cover(paper), findsOneWidget);
    pages.last.emit('ready');
    pages.last.emit('opened');
    await tester.pumpAndSettle();
    expect(cover(paper), findsNothing);
    expect(books.positions, isEmpty);
  });
}
