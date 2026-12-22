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

class ReadingSample extends StatelessWidget {
  const ReadingSample(this.style, {super.key});
  final ReaderStyle style;

  @override
  Widget build(BuildContext context) {
    final size = 16 * style[Measure.fontSize]! / 100;
    final indent = style[Measure.textIndent] ?? 0;
    final spacing = style[Measure.letterSpacing] ?? 0;
    final textStyle = TextStyle(
      fontFamily: switch (style.font) {
        ReaderFont.original || ReaderFont.system => null,
        ReaderFont.serif => 'serif',
        ReaderFont.sans => 'sans-serif',
        ReaderFont.mono => 'monospace',
      },
      fontWeight: style.bold ? FontWeight.bold : FontWeight.normal,
      fontSize: size,
      height: style[Measure.lineHeight],
      letterSpacing: size * spacing,
      color: style.foreground,
    );
    Widget paragraph(String text) => Text.rich(
      TextSpan(
        children: [
          if (indent > 0)
            WidgetSpan(
              child: SizedBox(
                width: MediaQuery.textScalerOf(context).scale(size) * indent,
              ),
            ),
          TextSpan(text: text),
        ],
      ),
      style: textStyle,
      textAlign: style.alignment == ReaderAlignment.justified
          ? TextAlign.justify
          : TextAlign.start,
    );
    final side = style[Measure.marginInline]! / 100;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: ColoredBox(
        color: style.background,
        child: FractionallySizedBox(
          widthFactor: 1 - side * 2,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 8 + style[Measure.marginBlock]! / 4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                paragraph(
                  libraryText(
                    context,
                    'The first ferry crossed the quiet bay.\nMorning light filled the sails.',
                    '清晨，第一班渡輪駛過寧靜的港灣。\n海面映著微光，風帆輕輕搖動。',
                  ),
                ),
                SizedBox(
                  height:
                      MediaQuery.textScalerOf(context).scale(size) *
                      (style[Measure.paragraphSpacing] ?? 1),
                ),
                paragraph(
                  libraryText(
                    context,
                    'On the pier, a sign read 港口 — Harbour.',
                    '岸邊的木牌上寫著 Harbour，指向遠方的燈塔。',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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

  void edit(ReaderStyle style) {
    draft.style = style;
    changed();
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String zh) => libraryText(context, en, zh);
    final style = draft.style;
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
                'Changing a color copies this theme to Custom, replacing its previous settings.',
                '調整顏色會將目前主題複製到「自訂」，取代先前的自訂設定。',
              ),
            ),
          if (style.contrast < 4.5)
            Text(
              t(
                'Low contrast. Try lighter text or a darker background, or reset the theme.',
                '對比偏低，請拉開文字與背景的明暗差異，或重置主題。',
              ),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          _ColorEditor(
            title: t('Text color', '文字顏色'),
            value: style.foreground,
            onChanged: (v) {
              draft.customize(foreground: v);
              changed();
            },
            endDrag: endDrag,
          ),
          _ColorEditor(
            title: t('Paper color', '背景顏色'),
            value: style.background,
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
