import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:drift/native.dart';
import 'package:e_viewer_core/src/data/library_database.dart';
import 'package:e_viewer_core/src/data/library_repository.dart';
import 'package:e_viewer_core/src/reader_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'legacy preference stays untouched until save and cards survive reopening',
    () async {
      final temp = await Directory.systemTemp.createTemp('reader_styles_');
      addTearDown(() => temp.delete(recursive: true));
      final file = File('${temp.path}/shelf.sqlite');
      Future<void> withLibrary(
        Future<void> Function(LibraryRepository) action,
      ) async {
        final db = LibraryDatabase(NativeDatabase(file));
        try {
          await action(
            LibraryRepository(db, Directory('${temp.path}/library')),
          );
        } finally {
          await db.close();
        }
      }

      final old = jsonEncode({'theme': 1, 'fontSize': 113, 'marginBlock': 28});
      await withLibrary((repo) async {
        await repo.savePreference('reader', old);
        final prefs = ReaderPreferences.decode(await repo.preference('reader'));
        final draft = prefs.draft()..activeTheme = ReaderTheme.forest;
        draft.style = draft.style.measure(Measure.paragraphSpacing, 1.5);
        draft.customize(background: const Color(0xffeeeedd));
        draft.style = draft.style.measure(Measure.letterSpacing, 0.08);
        expect(await repo.preference('reader'), old);
        await repo.savePreference('reader', draft.encode());
      });

      await withLibrary((repo) async {
        final saved = (await repo.preference('reader'))!;
        expect((jsonDecode(saved) as Map).containsKey('theme'), isFalse);
        final prefs = ReaderPreferences.decode(saved);
        expect(prefs.activeTheme, ReaderTheme.custom);
        expect(prefs.style[Measure.letterSpacing], 0.08);
        expect(prefs.style.background, const Color(0xffeeeedd));
        expect(
          prefs.styleFor(ReaderTheme.forest)[Measure.paragraphSpacing],
          1.5,
        );
        expect(
          prefs.styleFor(ReaderTheme.forest)[Measure.letterSpacing],
          isNull,
        );
        expect(prefs.styleFor(ReaderTheme.sepia)[Measure.fontSize], 113);
      });
    },
  );

  test('legacy colors and layout survive without writing duplicate fields', () {
    for (final (index, theme) in [
      ReaderTheme.light,
      ReaderTheme.sepia,
      ReaderTheme.dark,
    ].indexed) {
      final prefs = ReaderPreferences.decode(
        jsonEncode({
          'theme': index,
          'fontSize': 135.5,
          'lineHeight': 1.72,
          'marginInline': 7.5,
          'marginBlock': 22,
          'scrolled': true,
          'animated': false,
        }),
      );
      expect(prefs.activeTheme, theme);
      expect(prefs.style.background, theme.defaults.background);
      final json = jsonDecode(prefs.encode()) as Map;
      expect(
        json.keys,
        unorderedEquals(['activeTheme', 'themes', 'scrolled', 'animated']),
      );
      final saved = ReaderPreferences.decode(prefs.encode());
      expect(saved.webSettings, prefs.webSettings);
      expect(saved.style[Measure.fontSize], 135.5);
      expect(saved.style[Measure.lineHeight], 1.72);
      expect(saved.style[Measure.marginInline], 7.5);
      expect(saved.style[Measure.marginBlock], 22);
      expect(saved.scrolled, isTrue);
      expect(saved.animated, isFalse);
    }
  });

  test(
    'each property falls back independently, and CSS values are bounded',
    () {
      for (final s in [null, 'broken', '[]', '1', '{}']) {
        expect(ReaderPreferences.decode(s).activeTheme, ReaderTheme.light);
      }
      final prefs = ReaderPreferences.decode(
        jsonEncode({
          'activeTheme': 'future',
          'themes': {
            'light': {
              'fontSize': 'bad',
              'lineHeight': 2.1,
              'marginBlock': -1,
              'foreground': '#ff0000',
              'fontFamily': 'untrusted',
              'letterSpacing': 0.31,
              'justify': 17,
              'textIndent': 1.5,
            },
            'forest': false,
            'custom': {'background': '#123456', 'foreground': 'red;'},
          },
        }),
      );
      expect(prefs.activeTheme, ReaderTheme.light);
      expect(prefs.style[Measure.fontSize], 100);
      expect(prefs.style[Measure.lineHeight], 2.1);
      expect(prefs.style[Measure.marginBlock], 40);
      expect(prefs.style[Measure.letterSpacing], isNull);
      expect(prefs.style[Measure.textIndent], 1.5);
      expect(prefs.style.alignment, ReaderAlignment.original);
      expect(prefs.style.foreground, ReaderTheme.light.defaults.foreground);
      expect(prefs.style.font, ReaderFont.original);
      expect(
        prefs.styleFor(ReaderTheme.custom).foreground,
        ReaderTheme.custom.defaults.foreground,
      );
      expect(
        prefs.styleFor(ReaderTheme.custom).background,
        const Color(0xff123456),
      );
    },
  );

  test('original, explicit zero and maximum spacing are distinct', () {
    final prefs = ReaderPreferences();
    for (final key in [
      Measure.paragraphSpacing,
      Measure.letterSpacing,
      Measure.textIndent,
    ]) {
      for (final value in [key.max, 0.0, null]) {
        prefs.style = prefs.style.measure(key, value);
        expect(ReaderPreferences.decode(prefs.encode()).style[key], value);
        expect(prefs.webSettings[key.name], value);
        expect(prefs.style[Measure.lineHeight], 1.6);
      }
    }
  });

  test('draft isolates cards, reset, custom palette and global switches', () {
    final initial = ReaderPreferences();
    final draft = initial.draft()..scrolled = true;
    draft.style = draft.style
        .measure(Measure.paragraphSpacing, 1)
        .copyWith(
          bold: true,
          alignment: ReaderAlignment.start,
          font: ReaderFont.serif,
        );
    draft.customize(background: const Color(0xff123456));
    expect(draft.activeTheme, ReaderTheme.custom);
    expect(draft.style[Measure.paragraphSpacing], 1);
    draft.style = draft.style.measure(Measure.paragraphSpacing, 2);
    draft.activeTheme = ReaderTheme.forest;
    draft.style = draft.style.measure(Measure.letterSpacing, 0.12);
    draft.reset();
    final saved = ReaderPreferences.decode(draft.encode());
    expect(saved.style[Measure.letterSpacing], isNull);
    expect(saved.styleFor(ReaderTheme.light)[Measure.paragraphSpacing], 1);
    expect(saved.styleFor(ReaderTheme.custom)[Measure.paragraphSpacing], 2);
    expect(saved.styleFor(ReaderTheme.custom).font, ReaderFont.serif);
    expect(saved.styleFor(ReaderTheme.custom).bold, isTrue);
    expect(saved.styleFor(ReaderTheme.custom).alignment, ReaderAlignment.start);
    expect(saved.scrolled, isTrue);
    expect(initial.scrolled, isFalse);
    expect(initial.style[Measure.paragraphSpacing], isNull);
    for (final theme in ReaderTheme.values) {
      expect(theme.defaults.contrast, greaterThan(4.5));
    }
  });
}
