import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:e_viewer_core/src/data/library_database.dart';
import 'package:e_viewer_core/src/data/library_repository.dart';
import 'package:e_viewer_core/src/reader_diagnostics.dart';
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

  final saved = <String>[];

  @override
  Future<void> savePreference(String name, String value) async {
    saved.add(value);
  }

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

  Widget reader({TraceScenario? scenario}) => LibraryReaderScreen(
    scenario: scenario,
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

  group('reader toolbars', () {
    const brown = ReaderColors(
      foreground: Color(0xffdad1c5),
      background: Color(0xff2e2418),
    );
    final view = find.byKey(const ValueKey('page'));
    final title = find.text(book.title);
    final slider = find.byType(Slider);

    Future<_Page> open(WidgetTester tester, ReaderPreferences prefs) async {
      books.settings.complete(prefs.encode());
      await tester.pumpWidget(app());
      await tester.pump();
      final page = pages.single;
      page.emit('ready');
      page.emit('opened');
      await tester.pump();
      return page;
    }

    void checkBars(WidgetTester tester, Color paper, Color ink) {
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        paper,
      );
      for (final label in [title, find.text('40.0%')]) {
        final surface = tester.widget<Material>(
          find.ancestor(of: label, matching: find.byType(Material)).first,
        );
        expect(surface.color, paper);
        expect(surface.elevation, 0);
        final border = surface.shape! as Border;
        final top = label == title;
        expect(top ? border.top : border.bottom, BorderSide.none);
        final divider = top ? border.bottom : border.top;
        expect(divider.style, BorderStyle.solid);
        expect(divider.width, 0);
        expect(divider.color.a, inExclusiveRange(0, 0.25));
        expect(DefaultTextStyle.of(tester.element(label)).style.color, ink);
      }
      for (final icon in [
        find.byType(BackButtonIcon),
        find.byIcon(Icons.text_fields),
        find.byIcon(Icons.list),
      ]) {
        expect(IconTheme.of(tester.element(icon)).color, ink);
      }
      final progress = SliderTheme.of(tester.element(slider));
      expect(progress.activeTrackColor, ink);
      expect(progress.thumbColor, ink);
      expect(
        progress.inactiveTrackColor,
        Color.alphaBlend(ink.withValues(alpha: 0.16), paper),
      );
      expect(progress.overlayColor, ink.withValues(alpha: 0.12));
    }

    for (final theme in ReaderTheme.values) {
      testWidgets(
        '${theme.name}: paper and ink follow the book without moving the page',
        (tester) async {
          final prefs = ReaderPreferences(
            activeTheme: theme,
            customColors: brown,
          );
          final page = await open(tester, prefs);
          final original = tester.getRect(view);
          page.emit('tap');
          await tester.pumpAndSettle();
          checkBars(tester, prefs.colors.background, prefs.colors.foreground);
          expect(tester.getRect(view), original);
          page.emit('tap');
          await tester.pumpAndSettle();
          expect(slider, findsNothing);
          expect(title, findsNothing);
          expect(tester.getRect(view), original);
          expect(page.commands.single, contains('reader.open'));
          expect(books.positions, isEmpty);
        },
      );
    }

    for (final (paper, ink) in [
      (Colors.black, Colors.white),
      (Colors.white, Colors.black),
    ]) {
      testWidgets('low contrast on $paper changes controls only', (
        tester,
      ) async {
        final prefs = ReaderPreferences(
          activeTheme: ReaderTheme.custom,
          customColors: ReaderColors(foreground: paper, background: paper),
        );
        final page = await open(tester, prefs);
        page.emit('tap');
        await tester.pumpAndSettle();
        checkBars(tester, paper, ink);
        expect(page.commands.single, contains(jsonEncode(prefs.webSettings)));
        expect(books.saved, isEmpty);
      });
    }

    testWidgets('safe insets, chapter and optional controls on a light host', (
      tester,
    ) async {
      books.settings.complete(
        ReaderPreferences(
          activeTheme: ReaderTheme.custom,
          customColors: brown,
        ).encode(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(800, 600),
              padding: EdgeInsets.only(top: 44, bottom: 24),
            ),
            child: reader(scenario: TraceScenario.resume),
          ),
        ),
      );
      await tester.pump();
      final page = pages.single;
      page.emit('ready');
      page.emit('opened');
      page.send(
        jsonEncode({
          'type': 'relocate',
          'fraction': 0.5,
          'chapter': 'Chapter 2',
          'cfi': 'second',
        }),
      );
      page.emit('tap');
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getRect(view), const Rect.fromLTRB(0, 44, 800, 576));
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        brown.background,
      );
      final chapter = find.text('50.0% · Chapter 2');
      expect(
        DefaultTextStyle.of(tester.element(chapter)).style.color,
        brown.foreground,
      );
      for (final icon in [Icons.monitor_heart, Icons.monitor_heart_outlined]) {
        final control = find.byIcon(icon);
        if (readerDiagnostics) {
          expect(IconTheme.of(tester.element(control)).color, brown.foreground);
        } else {
          expect(control, findsNothing);
        }
      }
    });

    testWidgets('narrow reader seeks only after the slider is released', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(340, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final page = await open(
        tester,
        ReaderPreferences(activeTheme: ReaderTheme.sepia),
      );
      page.emit('tap');
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(tester.getCenter(slider));
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      expect(tester.widget<Slider>(slider).value, greaterThan(.4));
      expect(page.commands, hasLength(1));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(page.commands, hasLength(2));
      expect(page.commands.last, startsWith('window.reader.goToFraction('));
    });

    for (final action in ['Cancel', 'Done']) {
      testWidgets('$action restores both bars with the effective palette', (
        tester,
      ) async {
        final page = await open(
          tester,
          ReaderPreferences(activeTheme: ReaderTheme.dark),
        );
        page.emit('tap');
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.text_fields));
        await tester.pumpAndSettle();
        expect(title, findsNothing);
        final choice = find.text('Paper').first;
        await tester.ensureVisible(choice);
        await tester.pumpAndSettle();
        await tester.tap(choice);
        await tester.pumpAndSettle();
        expect(page.commands.last, contains('reader.preview'));
        await tester.tap(find.text(action));
        await tester.pumpAndSettle();
        expect(page.commands.last, contains('reader.finishPreview'));
        expect(title, findsNothing);
        page.send(
          jsonEncode({'type': 'previewFinished', 'request': 1, 'ok': true}),
        );
        await tester.pumpAndSettle();
        final saved = action == 'Done';
        final colors = (saved ? ReaderTheme.sepia : ReaderTheme.dark).defaults;
        checkBars(tester, colors.background, colors.foreground);
        expect(books.saved, hasLength(saved ? 1 : 0));
        expect(books.positions, isEmpty);
      });
    }
  });
}
