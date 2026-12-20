import 'volume.dart';

/// The target may be longer than the actual cut in a split-volume title.
/// A shortened match is a proposal, never automatic membership.
typedef ExtraMatch = ({NameHint hint, String cut, bool shortened});

final _spaces = RegExp(r'\s+');
final _letters = RegExp(r'\p{L}', unicode: true);
final _notLabel = RegExp(
  r'^(?:〈[上中下]〉|（[上中下]）|\([上中下]\)|[IVXLCDMⅠ-Ⅿ]+|'
  r'第\s*[0-9零〇一二三四五六七八九十百千兩.]+\s*[卷集冊]?|vol\.?\s*[0-9.]+)$',
  caseSensitive: false,
);

/// Index complete names separately from possible word-boundary cuts.
/// Matching walks the title, not the entire library for each new book.
class ExtraMatcher {
  ExtraMatcher(Iterable<String> names) {
    for (final name in names) {
      final full = normalizeSeries(name);
      if (full.isEmpty || full.length > 512) continue;
      _names[full] = name;
      for (final gap in _spaces.allMatches(full)) {
        (_partial[full.substring(0, gap.start)] ??= {}).add(full);
      }
    }
  }

  final _names = <String, String>{};
  final _partial = <String, Set<String>>{};
  final _parts = <String, Map<int, Set<String>>>{};
  final _confirmed = <(String, String), Set<String>>{};

  void addPart(
    String id,
    String text, {
    String? confirmedSeries,
    String? label,
  }) {
    if (text.length > 512) return;
    if (confirmedSeries != null && label != null) {
      final full = normalizeSeries(text);
      final tail = ' ${normalizeSeries(label)}';
      if (full.endsWith(tail)) {
        final cut = full.substring(0, full.length - tail.length);
        (_confirmed[(normalizeSeries(confirmedSeries), cut)] ??= {}).add(id);
      }
    }
    final key = extraKey(text);
    if (key.part == 0) return;
    ((_parts[key.name] ??= {})[key.part] ??= {}).add(id);
  }

  bool _paired(String id, String text) {
    final key = extraKey(text);
    if (key.part == 0) return false;
    final parts = _parts[key.name];
    return parts != null &&
        parts.entries.any(
          (e) =>
              e.key != key.part &&
              (e.value.length > 1 || !e.value.contains(id)),
        );
  }

  // An explicit choice relaxes corroboration for this title only. Metadata
  // and a preselected series page must not opt in on the user's behalf.
  ExtraMatch? match(
    String id,
    String raw, {
    String? target,
    bool assigned = false,
  }) {
    final text = raw.trim();
    if (text.length > 512 || _names.isEmpty) return null;
    final chosen = target == null ? null : normalizeSeries(target);
    final full = normalizeSeries(text);
    if (_names.containsKey(full) || chosen?.startsWith('$full ') == true) {
      return null;
    }
    final gaps = _spaces.allMatches(text).toList().reversed;
    ExtraMatch? result(String series, RegExpMatch gap, bool shortened) {
      final label = text.substring(gap.end);
      final clean = cleanSeries(label);
      if (!_letters.hasMatch(clean) || _notLabel.hasMatch(clean)) return null;
      return (
        hint: (
          prefix: _names[series]!,
          kind: HintKind.custom,
          value: extra(label),
        ),
        cut: text.substring(0, gap.start),
        shortened: shortened,
      );
    }

    for (final gap in gaps) {
      final prefix = normalizeSeries(text.substring(0, gap.start));
      if (_names.containsKey(prefix) && (chosen == null || chosen == prefix)) {
        return result(prefix, gap, false);
      }
    }
    final pair = _paired(id, text);
    final allowSingle = assigned && chosen != null;
    if (!allowSingle && !pair && _confirmed.isEmpty) return null;
    for (final gap in gaps) {
      final prefix = normalizeSeries(text.substring(0, gap.start));
      final targets = _partial[prefix];
      if (targets == null) continue;
      if (chosen == null && targets.length != 1) return null;
      final series = chosen ?? targets.single;
      if (!targets.contains(series)) continue;
      final others = _confirmed[(series, prefix)];
      if (allowSingle ||
          pair ||
          (others != null && (others.length > 1 || !others.contains(id)))) {
        return result(series, gap, true);
      }
    }
    return null;
  }
}
