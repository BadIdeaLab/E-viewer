import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart' show mapEquals;

enum ReaderTheme {
  light(0xff1c1c1e, 0xffffffff),
  sepia(0xff3b2f20, 0xfff4ecd8),
  mist(0xff29323a, 0xffe6eaed),
  forest(0xff223b31, 0xffdeebdb),
  dark(0xffd6d6d6, 0xff121212),
  night(0xffe4e4e7, 0xff000000),
  custom(0xff323046, 0xfff4f0fa);

  const ReaderTheme(this.ink, this.paper);
  final int ink, paper;
  ReaderColors get defaults =>
      ReaderColors(foreground: Color(ink), background: Color(paper));
}

enum ReaderFont { original, system, serif, sans, mono }

enum ReaderAlignment { original, justified, start }

/// A missing optional measurement leaves that property up to the book.
/// Keep continuous legacy slider values on read; steps only apply to edits.
enum Measure {
  fontSize(60, 220, 1, 100),
  lineHeight(1, 2.6, 0.1, 1.6),
  marginInline(0, 25, 1, 6),
  marginBlock(0, 120, 1, 40),
  paragraphSpacing(0, 2, 0.1),
  letterSpacing(0, 0.30, 0.01),
  textIndent(0, 3, 0.1);

  const Measure(this.min, this.max, this.step, [this.initial]);
  final double min, max, step;
  final double? initial;
  double? read(Object? value) =>
      value is num && value.isFinite && value >= min && value <= max
      ? value.toDouble()
      : initial;
}

String readerHex(Color color) =>
    '#${(color.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0')}';

Color _rgb(Object? value, Color fallback) =>
    value is String && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)
    ? Color(0xff000000 | int.parse(value.substring(1), radix: 16))
    : fallback;

class ReaderColors {
  const ReaderColors({required this.foreground, required this.background});

  final Color foreground, background;

  factory ReaderColors.custom(Map<String, dynamic> data) {
    final base = ReaderTheme.custom.defaults;
    return ReaderColors(
      foreground: _rgb(data['foreground'], base.foreground),
      background: _rgb(data['background'], base.background),
    );
  }

  double get contrast {
    final a = foreground.computeLuminance() + 0.05;
    final b = background.computeLuminance() + 0.05;
    return a > b ? a / b : b / a;
  }

  Map<String, String> toJson() => {
    'foreground': readerHex(foreground),
    'background': readerHex(background),
  };
}

class ReaderTypography {
  ReaderTypography({
    this.font = ReaderFont.original,
    this.bold = false,
    this.alignment = ReaderAlignment.original,
    Map<Measure, double> values = const {},
  }) : _values = Map.unmodifiable(values);

  final ReaderFont font;
  final bool bold;
  final ReaderAlignment alignment;
  final Map<Measure, double> _values;

  double? operator [](Measure key) => _values[key] ?? key.initial;

  ReaderTypography measure(Measure key, double? value) {
    final values = {..._values};
    if (key.read(value) case final double valid) {
      values[key] = valid;
    } else {
      values.remove(key);
    }
    return copyWith(values: values);
  }

  ReaderTypography copyWith({
    ReaderFont? font,
    bool? bold,
    ReaderAlignment? alignment,
    Map<Measure, double>? values,
  }) => ReaderTypography(
    font: font ?? this.font,
    bold: bold ?? this.bold,
    alignment: alignment ?? this.alignment,
    values: values ?? _values,
  );

  factory ReaderTypography.fromJson(Map<String, dynamic> json) {
    return ReaderTypography(
      font:
          ReaderFont.values.asNameMap()[json['fontFamily']] ??
          ReaderFont.original,
      bold: json['bold'] == true,
      alignment: switch (json['justify']) {
        true => ReaderAlignment.justified,
        false => ReaderAlignment.start,
        _ => ReaderAlignment.original,
      },
      values: {
        for (final m in Measure.values)
          if (m.read(json[m.name]) case final double value) m: value,
      },
    );
  }

  Map<String, Object?> toJson() => {
    for (final key in Measure.values) key.name: this[key],
    'fontFamily': font.name,
    'bold': bold,
    'justify': alignment == ReaderAlignment.original
        ? null
        : alignment == ReaderAlignment.justified,
  };
}

/// A single layout is shared across all palettes. The only mutable palette is
/// Custom; old per-card settings stay on disk until a changed draft is saved.
class ReaderPreferences {
  ReaderPreferences({
    this.activeTheme = ReaderTheme.light,
    this.scrolled = false,
    this.animated = true,
    this.needsMerge = false,
    ReaderTypography? typography,
    ReaderColors? customColors,
  }) : typography = typography ?? ReaderTypography(),
       _customColors = customColors ?? ReaderTheme.custom.defaults;

  ReaderTheme activeTheme;
  bool scrolled, animated;
  final bool needsMerge;
  ReaderTypography typography;
  ReaderColors _customColors;

  // Only the original, not a preview or a successfully saved draft, can
  // require confirmation before replacing a legacy multi-layout preference.
  ReaderPreferences draft() => ReaderPreferences(
    activeTheme: activeTheme,
    scrolled: scrolled,
    animated: animated,
    typography: typography,
    customColors: _customColors,
  );

  ReaderColors colorsFor(ReaderTheme theme) =>
      theme == ReaderTheme.custom ? _customColors : theme.defaults;
  ReaderColors get colors => colorsFor(activeTheme);
  void resetTypography() => typography = ReaderTypography();
  void resetCustomColors() => _customColors = ReaderTheme.custom.defaults;

  void customize({Color? foreground, Color? background}) {
    _customColors = ReaderColors(
      foreground: foreground ?? colors.foreground,
      background: background ?? colors.background,
    );
    activeTheme = ReaderTheme.custom;
  }

  factory ReaderPreferences.decode(String? saved) {
    if (saved == null) return ReaderPreferences();
    final Object? data;
    try {
      data = jsonDecode(saved);
    } on FormatException {
      return ReaderPreferences();
    }
    if (data is! Map<String, dynamic>) return ReaderPreferences();
    Map<String, dynamic> object(Object? raw) =>
        raw is Map<String, dynamic> ? raw : const {};

    final shared =
        data.containsKey('typography') || data.containsKey('customColors');
    final legacy =
        !shared &&
        !data.containsKey('activeTheme') &&
        !data.containsKey('themes');
    final active = legacy
        ? switch (data['theme']) {
            1 => ReaderTheme.sepia,
            2 => ReaderTheme.dark,
            _ => ReaderTheme.light,
          }
        : ReaderTheme.values.asNameMap()[data['activeTheme']] ??
              ReaderTheme.light;
    final cards = object(data['themes']);
    final source = shared
        ? data['typography']
        : legacy
        ? data
        : cards[active.name];
    final layout = ReaderTypography.fromJson(object(source));
    final values = layout.toJson();
    final differs =
        !shared &&
        ReaderTheme.values.any((theme) {
          final card = cards[theme.name];
          return theme != active &&
              card is Map<String, dynamic> &&
              !mapEquals(ReaderTypography.fromJson(card).toJson(), values);
        });
    return ReaderPreferences(
      activeTheme: active,
      typography: layout,
      customColors: ReaderColors.custom(
        object(shared ? data['customColors'] : cards['custom']),
      ),
      needsMerge: differs,
      scrolled: data['scrolled'] == true,
      animated: data['animated'] != false,
    );
  }

  String encode() => jsonEncode({
    'activeTheme': activeTheme.name,
    'scrolled': scrolled,
    'animated': animated,
    'typography': typography.toJson(),
    'customColors': _customColors.toJson(),
  });

  Map<String, Object?> get webSettings => {
    'flow': scrolled ? 'scrolled' : 'paginated',
    'animated': animated,
    ...typography.toJson(),
    ...colors.toJson(),
  };
}
