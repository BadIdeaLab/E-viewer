/// A non-null override with no label is an explicit "unnumbered" choice.
/// Null overrides inherit the detected position.
typedef Volume = ({int? number, String? label});
const unnumbered = (number: null, label: null);

Volume numbered(int number, [String? display]) =>
    (number: number, label: display ?? number.toString());
Volume extra(String label) => (number: null, label: label.trim());

extension VolumeOrder on Volume {
  bool get isExtra => number == null && label != null;
  int get _rank => number != null
      ? 0
      : isExtra
      ? 1
      : 2;
  int compare(Volume other) {
    final byType = _rank.compareTo(other._rank);
    if (byType != 0) return byType;
    if (number != null) return number!.compareTo(other.number!);
    if (label == null) return 0;
    final a = extraKey(label!);
    final b = extraKey(other.label!);
    final name = a.name.compareTo(b.name);
    return name != 0 ? name : a.part.compareTo(b.part);
  }
}

// 'special' is only for reading previously stored text labels.
enum HintKind { marked, bare, roman, special, custom }

typedef NameHint = ({String prefix, HintKind kind, Volume value});

String cleanSeries(String value) => value
    .replaceAllMapped(
      RegExp('[０-９]'),
      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xfee0),
    )
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');

String normalizeSeries(String text) => cleanSeries(text).toLowerCase();

final _part = RegExp(r'(?:〈([上中下])〉|（([上中下])）|\(([上中下])\))$');

/// Only a complete, terminal part marker affects order, never display text.
({String name, int part}) extraKey(String label) {
  final name = normalizeSeries(label);
  final match = _part.firstMatch(name);
  if (match == null || match.start == 0) return (name: name, part: 0);
  final part = match[1] ?? match[2] ?? match[3]!;
  return (
    name: name.substring(0, match.start).trimRight(),
    part: '上中下'.indexOf(part) + 1,
  );
}

final _marked = RegExp(
  r'(?:第\s*([0-9]{1,3}|[一二三四五六七八九十兩]{1,3})\s*[集卷冊]|vol\.\s*([0-9]{1,3}))$',
  caseSensitive: false,
);
final _bare = RegExp(r'\s([0-9]{2})$');
final _roman = RegExp(
  r'^(?=.)M{0,3}(?:CM|CD|D?C{0,3})(?:XC|XL|L?X{0,3})(?:IX|IV|V?I{0,3})$',
);

int? romanNumber(String text, {bool allowLetter = false}) {
  if (text.isEmpty || text.length > 15) return null;
  const numerals = [
    'I',
    'II',
    'III',
    'IV',
    'V',
    'VI',
    'VII',
    'VIII',
    'IX',
    'X',
    'XI',
    'XII',
    'L',
    'C',
    'D',
    'M',
  ];
  final token = text.toUpperCase().replaceAllMapped(
    RegExp('[Ⅰ-Ⅿ]'),
    (m) => numerals[m[0]!.codeUnitAt(0) - 0x2160],
  );
  if ((!allowLetter && text.length == 1 && text.codeUnitAt(0) < 128) ||
      !_roman.hasMatch(token)) {
    return null;
  }
  const values = {
    'I': 1,
    'V': 5,
    'X': 10,
    'L': 50,
    'C': 100,
    'D': 500,
    'M': 1000,
  };
  var sum = 0, last = 0;
  for (var i = token.length - 1; i >= 0; i--) {
    final n = values[token[i]]!;
    sum += n < last ? -n : n;
    last = n;
  }
  return sum;
}

Volume? metadataPosition(String? raw) {
  if (raw == null) return null;
  final text = cleanSeries(raw);
  final match = RegExp(r'^([0-9]+)(?:\.0+)?$').firstMatch(text);
  final n = match == null
      ? romanNumber(text, allowLetter: true)
      : int.tryParse(match[1]!);
  if (n == null || n <= 0) return null;
  return numbered(n, match?[1]);
}

int? _parseNumber(String value) {
  final number = int.tryParse(value);
  if (number != null) return number > 0 ? number : null;
  const digits = '零一二三四五六七八九';
  final parts = value.replaceAll('兩', '二').split('十');
  if (parts.length > 2 || parts.any((part) => part.length > 1)) return null;
  if (parts.length == 1) return digits.indexOf(parts.first);
  final tens = parts.first.isEmpty ? 1 : digits.indexOf(parts.first);
  return tens * 10 + (parts.last.isEmpty ? 0 : digits.indexOf(parts.last));
}

NameHint? parseSeriesName(String name) {
  final text = cleanSeries(name);
  if (text.length > 512) return null;
  final marked = _marked.firstMatch(text);
  final match = marked ?? _bare.firstMatch(text);
  if (match != null) {
    final prefix = text.substring(0, match.start).trim();
    final number = _parseNumber(match[1] ?? match[2]!);
    if (prefix.isEmpty || number == null) return null;
    return (
      prefix: prefix,
      kind: marked == null ? HintKind.bare : HintKind.marked,
      value: numbered(number, marked == null ? match[1] : null),
    );
  }
  final space = text.lastIndexOf(' ');
  if (space <= 0) return null;
  final roman = romanNumber(text.substring(space + 1));
  if (roman == null) return null;
  return (
    prefix: text.substring(0, space),
    kind: HintKind.roman,
    value: numbered(roman),
  );
}

/// Never treat an arbitrary word in a title as a volume. The prefix or the
/// number must also match independent evidence.
NameHint? embeddedRoman(String title, {String? series, int? number}) {
  if (title.length > 512 || (series == null && number == null)) return null;
  final words = cleanSeries(title).split(' ');
  for (var i = 1; i < words.length - 1; i++) {
    final n = romanNumber(words[i]);
    if (n == null) continue;
    final prefix = words.take(i).join(' ');
    if (n == number ||
        (series != null &&
            normalizeSeries(series) == normalizeSeries(prefix))) {
      return (prefix: prefix, kind: HintKind.roman, value: numbered(n));
    }
  }
  return null;
}
