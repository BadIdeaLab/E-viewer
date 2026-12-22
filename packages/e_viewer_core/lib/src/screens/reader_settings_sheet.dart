import 'dart:async';

import 'package:flutter/material.dart';

import '../library_text.dart';
import '../reader_preferences.dart';
import 'reader_style_controls.dart';

class ReaderSettingsSheet extends StatefulWidget {
  const ReaderSettingsSheet({
    super.key,
    required this.current,
    required this.onPreview,
    required this.onSave,
    required this.fixedLayout,
  });

  final ReaderPreferences current;
  final ValueChanged<ReaderPreferences> onPreview;
  final Future<void> Function(ReaderPreferences) onSave;
  final bool fixedLayout;
  @override
  State<ReaderSettingsSheet> createState() => _ReaderSettingsSheetState();
}

class _ReaderSettingsSheetState extends State<ReaderSettingsSheet> {
  late final _draft = widget.current.draft();
  StylePanel? _panel;
  bool _saving = false;
  bool _failed = false;
  Timer? _timer;
  double _drag = 0;
  String t(String en, String zh) => libraryText(context, en, zh);
  ReaderStyle get _style => _draft.style;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _changed() {
    setState(() {});
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 150), _preview);
  }

  void _preview() {
    _timer?.cancel();
    widget.onPreview(_draft.draft());
  }

  Future<void> _finish() async {
    if (_saving) return;
    _timer?.cancel();
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.onSave(_draft);
      if (mounted) Navigator.pop(context, _draft);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  String _name(ReaderTheme theme) => switch (theme) {
    ReaderTheme.light => t('Original', '原始'),
    ReaderTheme.sepia => t('Paper', '紙書'),
    ReaderTheme.mist => t('Mist', '柔霧'),
    ReaderTheme.forest => t('Forest', '森林'),
    ReaderTheme.dark => t('Dusk', '暮色'),
    ReaderTheme.night => t('Midnight', '極夜'),
    ReaderTheme.custom => t('Custom', '自訂'),
  };

  Widget _header() {
    final theme = Theme.of(context);
    final heading = _panel?.title(context) ?? t('Themes & settings', '主題與設定');
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) => _drag = 0,
      onVerticalDragUpdate: (event) => _drag += event.delta.dy,
      onVerticalDragEnd: (event) {
        if (!_saving && (_drag > 48 || (event.primaryVelocity ?? 0) > 550)) {
          Navigator.pop(context);
        }
      },
      child: Column(
        children: [
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Row(
            children: [
              if (_panel != null)
                BackButton(onPressed: () => setState(() => _panel = null))
              else
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(t('Cancel', '取消')),
                ),
              Expanded(
                child: Text(
                  heading,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: _finish,
                child: Text(_failed ? t('Retry', '重試') : t('Done', '完成')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final panel = _panel;
    return PopScope<ReaderPreferences>(
      canPop: !_saving && panel == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_saving && panel != null) setState(() => _panel = null);
      },
      child: SafeArea(
        top: false,
        child: AbsorbPointer(
          absorbing: _saving,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.79,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _header(),
                if (_saving) const LinearProgressIndicator(),
                if (_failed)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      t('Could not save. Retry or cancel.', '無法儲存，請重試或取消。'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const Divider(height: 1),
                Flexible(
                  child: SingleChildScrollView(
                    key: ValueKey(panel),
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.fixedLayout)
                          Text(
                            t(
                              'Fixed layout: page typography and colors are set by the book.',
                              '固定版面由原書決定，排版與配色只會套用至可重排書籍。',
                            ),
                          ),
                        if (panel == null)
                          ..._topLevel()
                        else ...[
                          Text(
                            t('Preview · sample text', '預覽 · 範例文字'),
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          const SizedBox(height: 6),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight:
                                  MediaQuery.sizeOf(context).height * 0.24,
                            ),
                            child: SingleChildScrollView(
                              child: ReadingSample(_style),
                            ),
                          ),
                          const SizedBox(height: 10),
                          ReaderStyleControls(
                            panel: panel,
                            draft: _draft,
                            changed: _changed,
                            endDrag: _preview,
                          ),
                        ],
                        const Divider(),
                        TextButton.icon(
                          icon: const Icon(Icons.restart_alt),
                          label: Text(t('Reset this theme', '重置本主題')),
                          onPressed: () {
                            _draft.reset();
                            _changed();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _topLevel() {
    final value = _style[Measure.fontSize]!;
    final current = _draft.activeTheme;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    void resize(double delta) {
      _draft.style = _style.measure(
        Measure.fontSize,
        (value + delta).clamp(60, 220).toDouble(),
      );
      _changed();
    }

    return [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton(
            onPressed: value > 60 ? () => resize(-5) : null,
            child: Text('A−', semanticsLabel: t('Smaller text', '縮小字級')),
          ),
          Text('${value.round()}%', style: theme.textTheme.titleMedium),
          OutlinedButton(
            onPressed: value < 220 ? () => resize(5) : null,
            child: Text('A+', semanticsLabel: t('Larger text', '放大字級')),
          ),
        ],
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, box) {
          final count =
              (box.maxWidth / MediaQuery.textScalerOf(context).scale(88))
                  .floor()
                  .clamp(1, 4);
          final width = (box.maxWidth - 8 * (count - 1)) / count;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final card in ReaderTheme.values)
                SizedBox(width: width, child: _card(card, colors)),
            ],
          );
        },
      ),
      const SizedBox(height: 12),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(t('Scroll instead of pages', '捲動閱讀')),
        value: _draft.scrolled,
        onChanged: (v) {
          _draft.scrolled = v;
          _changed();
        },
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(t('Slide animation', '滑動翻頁動畫')),
        value: _draft.animated,
        onChanged: (v) {
          _draft.animated = v;
          _changed();
        },
      ),
      const Divider(),
      Text(
        _name(current),
        style: theme.textTheme.labelLarge?.copyWith(color: colors.primary),
      ),
      for (final item in StylePanel.values)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(switch (item) {
            StylePanel.typography => Icons.text_fields,
            StylePanel.paragraphs => Icons.format_line_spacing,
            StylePanel.characters => Icons.format_indent_increase,
            StylePanel.margins => Icons.margin_outlined,
            StylePanel.colors => Icons.palette_outlined,
          }),
          title: Text(item.title(context)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => setState(() => _panel = item),
        ),
    ];
  }

  Widget _card(ReaderTheme theme, ColorScheme colors) {
    final selected = theme == _draft.activeTheme;
    final sample = _draft.styleFor(theme);
    return Semantics(
      selected: selected,
      child: Material(
        color: sample.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            _draft.activeTheme = theme;
            _changed();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Center(
                      child: ExcludeSemantics(
                        child: Text(
                          'Aa',
                          style: TextStyle(
                            fontSize: 20,
                            color: sample.foreground,
                            fontWeight: sample.bold
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    ),
                    if (selected)
                      Align(
                        alignment: Alignment.topRight,
                        child: Icon(
                          Icons.check_circle,
                          size: 16,
                          color: sample.foreground,
                        ),
                      ),
                  ],
                ),
                Text(
                  _name(theme),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: sample.foreground),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
