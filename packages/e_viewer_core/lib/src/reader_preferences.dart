import 'dart:convert';
import 'dart:ui';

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
  ReaderStyle get defaults =>
      ReaderStyle(foreground: Color(ink), background: Color(paper));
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

class ReaderStyle {
  ReaderStyle({
    required this.foreground,
    required this.background,
    this.font = ReaderFont.original,
    this.bold = false,
    this.alignment = ReaderAlignment.original,
    Map<Measure, double> values = const {},
  }) : _values = Map.unmodifiable(values);

  final Color foreground, background;
  final ReaderFont font;
  final bool bold;
  final ReaderAlignment alignment;
  final Map<Measure, double> _values;

  double? operator [](Measure key) => _values[key] ?? key.initial;

  double get contrast {
    final a = foreground.computeLuminance() + 0.05;
    final b = background.computeLuminance() + 0.05;
    return a > b ? a / b : b / a;
  }

  ReaderStyle measure(Measure key, double? value) {
    final values = {..._values};
    if (key.read(value) case final double valid) {
      values[key] = valid;
    } else {
      values.remove(key);
    }
    return copyWith(values: values);
  }

  ReaderStyle copyWith({
    Color? foreground,
    Color? background,
    ReaderFont? font,
    bool? bold,
    ReaderAlignment? alignment,
    Map<Measure, double>? values,
  }) => ReaderStyle(
    foreground: foreground ?? this.foreground,
    background: background ?? this.background,
    font: font ?? this.font,
    bold: bold ?? this.bold,
    alignment: alignment ?? this.alignment,
    values: values ?? _values,
  );

  factory ReaderStyle.fromJson(ReaderTheme theme, Map<String, dynamic> json) {
    final base = theme.defaults;
    final custom = theme == ReaderTheme.custom;
    return ReaderStyle(
      foreground: custom
          ? _rgb(json['foreground'], base.foreground)
          : base.foreground,
      background: custom
          ? _rgb(json['background'], base.background)
          : base.background,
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

  Map<String, Object?> toJson({bool colors = true}) => {
    for (final key in Measure.values) key.name: this[key],
    'fontFamily': font.name,
    'bold': bold,
    'justify': alignment == ReaderAlignment.original
        ? null
        : alignment == ReaderAlignment.justified,
    if (colors) 'foreground': readerHex(foreground),
    if (colors) 'background': readerHex(background),
  };
}

/// Only an explicit save serializes this draft. Styles are immutable so the
/// reader and an open sheet can safely share unchanged presets.
class ReaderPreferences {
  ReaderPreferences({
    this.activeTheme = ReaderTheme.light,
    this.scrolled = false,
    this.animated = true,
    Map<ReaderTheme, ReaderStyle> styles = const {},
  }) : _styles = {...styles};

  ReaderTheme activeTheme;
  bool scrolled, animated;
  final Map<ReaderTheme, ReaderStyle> _styles;

  ReaderPreferences draft() => ReaderPreferences(
    activeTheme: activeTheme,
    scrolled: scrolled,
    animated: animated,
    styles: _styles,
  );

  ReaderStyle styleFor(ReaderTheme theme) => _styles[theme] ?? theme.defaults;
  ReaderStyle get style => styleFor(activeTheme);
  set style(ReaderStyle value) => _styles[activeTheme] = value;
  void reset() => _styles.remove(activeTheme);

  void customize({Color? foreground, Color? background}) {
    final source = style;
    activeTheme = ReaderTheme.custom;
    style = source.copyWith(foreground: foreground, background: background);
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
    final prefs = ReaderPreferences(
      scrolled: data['scrolled'] == true,
      animated: data['animated'] != false,
    );
    if (data.containsKey('activeTheme') || data.containsKey('themes')) {
      prefs.activeTheme =
          ReaderTheme.values.asNameMap()[data['activeTheme']] ??
          ReaderTheme.light;
      final themes = data['themes'];
      if (themes is Map) {
        for (final theme in ReaderTheme.values) {
          if (themes[theme.name] case final Map<String, dynamic> json) {
            prefs._styles[theme] = ReaderStyle.fromJson(theme, json);
          }
        }
      }
    } else {
      prefs.activeTheme = switch (data['theme']) {
        1 => ReaderTheme.sepia,
        2 => ReaderTheme.dark,
        _ => ReaderTheme.light,
      };
      prefs.style = ReaderStyle.fromJson(prefs.activeTheme, data);
    }
    return prefs;
  }

  String encode() => jsonEncode({
    'activeTheme': activeTheme.name,
    'scrolled': scrolled,
    'animated': animated,
    'themes': {
      for (final e in _styles.entries)
        e.key.name: e.value.toJson(colors: e.key == ReaderTheme.custom),
    },
  });

  Map<String, Object?> get webSettings => {
    'flow': scrolled ? 'scrolled' : 'paginated',
    'animated': animated,
    ...style.toJson(),
  };
}
