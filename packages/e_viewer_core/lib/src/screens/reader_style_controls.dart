import 'package:flutter/material.dart';

import '../library_text.dart';
import '../reader_preferences.dart';

enum StylePanel { typography, paragraphs, characters, margins, colors }

extension PanelLabels on StylePanel {
  String title(BuildContext context) {
    String t(String en, String zh) => libraryText(context, en, zh);
    return switch (this) {
      StylePanel.typography => t('Font & weight', '字體與粗細'),
      StylePanel.paragraphs => t('Lines & paragraphs', '行距與段落'),
      StylePanel.characters => t('Characters & indent', '字元間距與縮排'),
      StylePanel.margins => t('Page margins', '頁面邊距'),
      StylePanel.colors => t('Text & paper colors', '文字與背景顏色'),
    };
  }
}

String fontLabel(BuildContext context, ReaderFont font) {
  String t(String en, String zh) => libraryText(context, en, zh);
  return switch (font) {
    ReaderFont.original => t('As published', '依原書'),
    ReaderFont.system => t('System', '系統字體'),
    ReaderFont.serif => t('Serif', '襯線體'),
    ReaderFont.sans => t('Sans serif', '無襯線體'),
    ReaderFont.mono => t('Monospace', '等寬字體'),
  };
}

class ReaderStyleControls extends StatelessWidget {
  const ReaderStyleControls({
    super.key,
    required this.panel,
    required this.draft,
    required this.changed,
    required this.endDrag,
  });

  final StylePanel panel;
  final ReaderPreferences draft;
  final VoidCallback changed, endDrag;

  void edit(ReaderTypography style) {
    draft.typography = style;
    changed();
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String zh) => libraryText(context, en, zh);
    final style = draft.typography;
    Widget slider(Measure key, String label, String unit) {
      final value = style[key];
      final digits = key.step == 0.01
          ? 2
          : key.step == 1
          ? 0
          : 1;
      String format(double n) => '${n.toStringAsFixed(digits)}$unit';
      final display = value == null ? t('As published', '依原書') : format(value);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              if (value == null)
                TextButton(
                  onPressed: () => edit(style.measure(key, 0)),
                  child: Text('$display → 0'),
                )
              else
                Text(display, style: Theme.of(context).textTheme.labelLarge),
              IconButton(
                tooltip: t('Reset $label', '重置$label'),
                icon: const Icon(Icons.restart_alt),
                onPressed: value == key.initial
                    ? null
                    : () => edit(style.measure(key, null)),
              ),
            ],
          ),
          Slider(
            key: ValueKey(key),
            min: key.min,
            max: key.max,
            divisions: ((key.max - key.min) / key.step).round(),
            value: value ?? key.min,
            label: display,
            semanticFormatterCallback: (n) =>
                '$label: ${value == null ? display : format(n)}',
            onChanged: (n) => edit(
              style.measure(key, double.parse(n.toStringAsFixed(digits))),
            ),
            onChangeEnd: (_) => endDrag(),
          ),
        ],
      );
    }

    final em = t(' em', ' 字');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (panel) {
        StylePanel.typography => [
          slider(Measure.fontSize, t('Font size', '字級'), '%'),
          Wrap(
            spacing: 8,
            children: [
              for (final f in ReaderFont.values)
                ChoiceChip(
                  selected: f == style.font,
                  label: Text(fontLabel(context, f)),
                  onSelected: (_) => edit(style.copyWith(font: f)),
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t('Bold text', '粗體')),
            value: style.bold,
            onChanged: (v) => edit(style.copyWith(bold: v)),
          ),
        ],
        StylePanel.paragraphs => [
          slider(Measure.lineHeight, t('Line height', '行距'), '×'),
          slider(Measure.paragraphSpacing, t('Paragraph spacing', '段落距離'), em),
          Text(t('Justify text', '文字齊行')),
          Wrap(
            spacing: 8,
            children: [
              for (final a in ReaderAlignment.values)
                ChoiceChip(
                  selected: a == style.alignment,
                  label: Text(switch (a) {
                    ReaderAlignment.original => t('As published', '依原書'),
                    ReaderAlignment.justified => t('On', '開啟'),
                    ReaderAlignment.start => t('Off', '關閉'),
                  }),
                  onSelected: (_) => edit(style.copyWith(alignment: a)),
                ),
            ],
          ),
        ],
        StylePanel.characters => [
          slider(Measure.letterSpacing, t('Letter spacing', '字元間距'), em),
          slider(Measure.textIndent, t('First line indent', '首行縮排'), em),
        ],
        StylePanel.margins => [
          slider(Measure.marginInline, t('Side margins', '左右邊距'), '%'),
          slider(Measure.marginBlock, t('Top & bottom', '上下邊距'), ' px'),
        ],
        StylePanel.colors => [
          if (draft.activeTheme != ReaderTheme.custom)
            Text(
              t(
                'Changing a color replaces the Custom palette with these two colors.',
                '調整任一顏色，會以目前的文字與背景色取代「自訂」配色。',
              ),
            ),
          if (draft.colors.contrast < 4.5)
            Text(
              t(
                'Low contrast. Try lighter text or a darker background, or reset the colors.',
                '對比偏低，請拉開文字與背景的明暗差異，或重置配色。',
              ),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          _ColorEditor(
            title: t('Text color', '文字顏色'),
            value: draft.colors.foreground,
            onChanged: (v) {
              draft.customize(foreground: v);
              changed();
            },
            endDrag: endDrag,
          ),
          _ColorEditor(
            title: t('Paper color', '背景顏色'),
            value: draft.colors.background,
            onChanged: (v) {
              draft.customize(background: v);
              changed();
            },
            endDrag: endDrag,
          ),
        ],
      },
    );
  }
}

class _ColorEditor extends StatelessWidget {
  const _ColorEditor({
    required this.title,
    required this.value,
    required this.onChanged,
    required this.endDrag,
  });

  final String title;
  final Color value;
  final ValueChanged<Color> onChanged;
  final VoidCallback endDrag;

  @override
  Widget build(BuildContext context) {
    final rgb = value.toARGB32();
    const channels = ['R', 'G', 'B'];
    return Column(
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: value,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text('$title  ${readerHex(value)}')),
          ],
        ),
        for (final (i, name) in channels.indexed)
          Builder(
            builder: (context) {
              final shift = 16 - i * 8;
              final channel = (rgb >> shift) & 255;
              return Row(
                children: [
                  Text(name),
                  Expanded(
                    child: Slider(
                      min: 0,
                      max: 255,
                      divisions: 255,
                      value: channel.toDouble(),
                      semanticFormatterCallback: (v) =>
                          '$title $name ${v.round()}',
                      onChanged: (v) => onChanged(
                        Color((rgb & ~(255 << shift)) | (v.round() << shift)),
                      ),
                      onChangeEnd: (_) => endDrag(),
                    ),
                  ),
                  Text('$channel'),
                ],
              );
            },
          ),
      ],
    );
  }
}
