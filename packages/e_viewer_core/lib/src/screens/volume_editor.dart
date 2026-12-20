import 'package:flutter/material.dart';

import '../library_text.dart';
import '../series/series_index.dart';

String positionText(BuildContext context, Volume volume) {
  String t(String en, String zh) => libraryText(context, en, zh);
  final label = volume.label;
  if (label == null) return t('Unnumbered', '卷次未定');
  return volume.isExtra
      ? t('Extra · $label', '番外 · $label')
      : t('Vol. $label', '第 $label 卷');
}

/// Null result means cancel. A result with a null value restores inference.
Future<({Volume? value})?> editPosition(
  BuildContext context,
  Volume current, {
  String? suggestion,
}) => showDialog<({Volume? value})>(
  context: context,
  builder: (_) => _VolumeEditor(current, suggestion),
);

enum _Kind { number, extra, unknown }

class _VolumeEditor extends StatefulWidget {
  const _VolumeEditor(this.current, this.suggestion);
  final String? suggestion;
  final Volume current;
  @override
  State<_VolumeEditor> createState() => _VolumeEditorState();
}

class _VolumeEditorState extends State<_VolumeEditor> {
  late final _number = TextEditingController(
    text: widget.current.number == null ? '' : widget.current.label,
  );
  late final _extra = TextEditingController(
    text: widget.current.isExtra
        ? widget.current.label
        : widget.suggestion ?? '',
  );
  late _Kind _kind = widget.current.number != null
      ? _Kind.number
      : widget.current.isExtra
      ? _Kind.extra
      : _Kind.unknown;
  String t(String en, String zh) => libraryText(context, en, zh);
  void _finish(Volume? value) => Navigator.pop(context, (value: value));
  @override
  void dispose() {
    _number.dispose();
    _extra.dispose();
    super.dispose();
  }

  // A null result is invalid input. A cleared number restores detection.
  ({Volume? value})? _readInput() {
    switch (_kind) {
      case _Kind.unknown:
        return (value: unnumbered);
      case _Kind.extra:
        final text = _extra.text.trim();
        return text.isEmpty ? null : (value: extra(text));
      case _Kind.number:
        final digits = cleanSeries(_number.text);
        if (digits.isEmpty) return (value: null);
        if (!RegExp(r'^[0-9]+$').hasMatch(digits)) return null;
        final number = int.tryParse(digits);
        if (number == null || number < 1) return null;
        return (value: numbered(number, digits));
    }
  }

  void _apply() {
    // A tap can arrive after the text changed but before the next build.
    final input = _readInput();
    if (input != null) _finish(input.value);
  }

  @override
  Widget build(BuildContext context) {
    final numeric = _kind == _Kind.number;
    final valid = _readInput() != null;
    return AlertDialog(
      title: Text(t('Edit volume', '編輯卷次')),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            children: [
              for (final kind in _Kind.values)
                ChoiceChip(
                  label: Text(switch (kind) {
                    _Kind.number => t('Main', '正篇'),
                    _Kind.extra => t('Extra', '番外'),
                    _Kind.unknown => t('Unnumbered', '未指定'),
                  }),
                  selected: _kind == kind,
                  onSelected: (_) => setState(() => _kind = kind),
                ),
            ],
          ),
          if (_kind == _Kind.unknown && widget.suggestion != null)
            TextButton.icon(
              onPressed: () => _finish(extra(widget.suggestion!)),
              icon: const Icon(Icons.auto_awesome_outlined),
              label: Text(
                t(
                  'Use extra: ${widget.suggestion}',
                  '套用番外：${widget.suggestion}',
                ),
              ),
            ),
          if (_kind != _Kind.unknown)
            TextField(
              key: ValueKey(_kind),
              controller: numeric ? _number : _extra,
              keyboardType: numeric ? TextInputType.number : TextInputType.text,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: numeric
                    ? t('Volume number', '卷號')
                    : t('Extra title', '番外名稱'),
                helperText: numeric
                    ? t('Clear to detect automatically', '清空恢復自動判斷')
                    : null,
                errorText: valid
                    ? null
                    : numeric
                    ? t('Enter a positive integer', '請輸入正整數')
                    : t('Enter a title', '請填寫名稱'),
              ),
            ),
          TextButton(
            onPressed: () => _finish(null),
            child: Text(t('Use detected volume', '恢復自動卷次')),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Cancel', '取消')),
        ),
        FilledButton(
          onPressed: valid ? _apply : null,
          child: Text(t('Apply', '套用')),
        ),
      ],
    );
  }
}
