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
    'legacy preference stays untouched until save and shared settings survive reopening',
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
        draft.typography = draft.typography.measure(
          Measure.paragraphSpacing,
          1.5,
        );
        draft.customize(background: const Color(0xffeeeedd));
        draft.typography = draft.typography.measure(
          Measure.letterSpacing,
          0.08,
        );
        expect(await repo.preference('reader'), old);
        await repo.savePreference('reader', draft.encode());
      });

      await withLibrary((repo) async {
        final saved = (await repo.preference('reader'))!;
        expect((jsonDecode(saved) as Map).containsKey('theme'), isFalse);
        final prefs = ReaderPreferences.decode(saved);
        expect(prefs.activeTheme, ReaderTheme.custom);
        expect(prefs.typography[Measure.letterSpacing], 0.08);
        expect(prefs.colors.background, const Color(0xffeeeedd));
        for (final theme in ReaderTheme.values) {
          prefs.activeTheme = theme;
          expect(prefs.typography[Measure.paragraphSpacing], 1.5);
          expect(prefs.typography[Measure.letterSpacing], 0.08);
          expect(prefs.typography[Measure.fontSize], 113);
        }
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
      expect(prefs.colors.background, theme.defaults.background);
      final json = jsonDecode(prefs.encode()) as Map;
      expect(
        json.keys,
        unorderedEquals([
          'activeTheme',
          'typography',
          'customColors',
          'scrolled',
          'animated',
        ]),
      );
      final saved = ReaderPreferences.decode(prefs.encode());
      expect(saved.webSettings, prefs.webSettings);
      expect(saved.typography[Measure.fontSize], 135.5);
      expect(saved.typography[Measure.lineHeight], 1.72);
      expect(saved.typography[Measure.marginInline], 7.5);
      expect(saved.typography[Measure.marginBlock], 22);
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
      expect(prefs.typography[Measure.fontSize], 100);
      expect(prefs.typography[Measure.lineHeight], 2.1);
      expect(prefs.typography[Measure.marginBlock], 40);
      expect(prefs.typography[Measure.letterSpacing], isNull);
      expect(prefs.typography[Measure.textIndent], 1.5);
      expect(prefs.typography.alignment, ReaderAlignment.original);
      expect(prefs.colors.foreground, ReaderTheme.light.defaults.foreground);
      expect(prefs.typography.font, ReaderFont.original);
      expect(
        prefs.colorsFor(ReaderTheme.custom).foreground,
        ReaderTheme.custom.defaults.foreground,
      );
      expect(
        prefs.colorsFor(ReaderTheme.custom).background,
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
        prefs.typography = prefs.typography.measure(key, value);
        expect(ReaderPreferences.decode(prefs.encode()).typography[key], value);
        expect(prefs.webSettings[key.name], value);
        expect(prefs.typography[Measure.lineHeight], 1.6);
      }
    }
  });

  test('draft isolates cards, reset, custom palette and global switches', () {
    final initial = ReaderPreferences();
    final draft = initial.draft()..scrolled = true;
    draft.typography = draft.typography
        .measure(Measure.paragraphSpacing, 1)
        .copyWith(
          bold: true,
          alignment: ReaderAlignment.start,
          font: ReaderFont.serif,
        );
    draft.customize(background: const Color(0xff123456));
    expect(draft.activeTheme, ReaderTheme.custom);
    expect(draft.typography[Measure.paragraphSpacing], 1);
    draft.typography = draft.typography.measure(Measure.paragraphSpacing, 2);
    draft.activeTheme = ReaderTheme.forest;
    draft.typography = draft.typography.measure(Measure.letterSpacing, 0.12);
    final saved = ReaderPreferences.decode(draft.encode());
    for (final theme in ReaderTheme.values) {
      saved.activeTheme = theme;
      expect(saved.typography[Measure.letterSpacing], 0.12);
      expect(saved.typography[Measure.paragraphSpacing], 2);
      expect(saved.typography.font, ReaderFont.serif);
      expect(saved.typography.bold, isTrue);
      expect(saved.typography.alignment, ReaderAlignment.start);
      expect(theme.defaults.contrast, greaterThan(4.5));
    }
    saved.resetTypography();
    expect(saved.typography[Measure.letterSpacing], isNull);
    expect(saved.colors.background, const Color(0xff123456));
    expect(saved.colors.foreground, ReaderTheme.light.defaults.foreground);
    saved.typography = saved.typography.measure(Measure.fontSize, 129);
    saved.resetCustomColors();
    expect(saved.colors.background, ReaderTheme.custom.defaults.background);
    expect(saved.typography[Measure.fontSize], 129);
    expect(saved.scrolled, isTrue);
    expect(initial.scrolled, isFalse);
    expect(initial.typography[Measure.paragraphSpacing], isNull);
  });

  test(
    'alpha.3 uses the saved card layout and preserves custom colors only',
    () {
      final old = ReaderPreferences.decode(
        jsonEncode({
          'activeTheme': 'sepia',
          'themes': {
            'sepia': {'fontSize': 125, 'letterSpacing': 0, 'justify': false},
            'night': {'fontSize': 90, 'bold': true},
            'custom': {
              'foreground': '#123abc',
              'background': '#fedcba',
              'fontSize': 80,
            },
          },
        }),
      );
      expect(old.needsMerge, isTrue);
      final draft = old.draft()..activeTheme = ReaderTheme.night;
      expect(draft.typography[Measure.fontSize], 125);
      expect(draft.typography[Measure.letterSpacing], 0);
      expect(draft.typography.bold, isFalse);
      expect(draft.typography.alignment, ReaderAlignment.start);
      draft.typography = draft.typography.measure(Measure.fontSize, 135);
      expect(old.typography[Measure.fontSize], 125);
      final json = jsonDecode(draft.encode()) as Map;
      expect(json.containsKey('themes'), isFalse);
      expect(json['customColors'], {
        'foreground': '#123abc',
        'background': '#fedcba',
      });
      expect(json['typography'], isNot(contains('foreground')));
      final saved = ReaderPreferences.decode(draft.encode());
      expect(saved.needsMerge, isFalse);
      expect(saved.activeTheme, ReaderTheme.night);
      saved.activeTheme = ReaderTheme.sepia;
      expect(saved.typography[Measure.fontSize], 135);
      saved.activeTheme = ReaderTheme.custom;
      expect(saved.webSettings['foreground'], '#123abc');
      expect(saved.typography[Measure.fontSize], 135);
    },
  );

  test('only divergent saved layouts require consent, not palette differences', () {
    expect(
      ReaderPreferences.decode(
        '{"activeTheme":"custom","themes":{"custom":{"foreground":"#bbbbbb"},"forest":{"fontSize":100}}}',
      ).needsMerge,
      isFalse,
    );
    expect(
      ReaderPreferences.decode(
        '{"activeTheme":"forest","themes":{"custom":{"textIndent":0}}}',
      ).needsMerge,
      isTrue,
    );
    final prefs = ReaderPreferences.decode(
      '{"activeTheme":"custom","typography":{"letterSpacing":0,"fontSize":999},"customColors":{"foreground":"url()","background":"#112233"}}',
    );
    expect(prefs.typography[Measure.letterSpacing], 0);
    expect(prefs.typography[Measure.fontSize], 100);
    expect(prefs.colors.foreground, ReaderTheme.custom.defaults.foreground);
    expect(prefs.colors.background, const Color(0xff112233));
  });
}
