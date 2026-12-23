import 'dart:async';

import 'package:flutter/material.dart';

import '../library_text.dart';
import '../reader_preferences.dart';
import 'reader_style_controls.dart';

Future<ReaderPreferences?> showReaderSettings({
  required BuildContext context,
  required ReaderPreferences current,
  required bool fixedLayout,
  required ValueChanged<ReaderPreferences> onPreview,
  required Future<void> Function(ReaderPreferences) onSave,
}) => showModalBottomSheet<ReaderPreferences>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag: false,
  showDragHandle: false,
  elevation: 0,
  barrierColor: Colors.transparent,
  backgroundColor: Colors.transparent,
  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width),
  builder: (_) => ReaderSettingsSheet(
    current: current,
    fixedLayout: fixedLayout,
    onPreview: onPreview,
    onSave: onSave,
  ),
);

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
  double _expansion = 0;
  bool _dragging = false;
  bool _confirmed = false;
  String t(String en, String zh) => libraryText(context, en, zh);
  ReaderTypography get _style => _draft.typography;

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
    if (!mounted || _saving || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _timer?.cancel();
    widget.onPreview(_draft.draft());
  }

  Future<bool> _confirmMerge() async {
    final name = _name(widget.current.activeTheme);
    return await showDialog<bool>(
          context: context,
          useRootNavigator: false,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Text(t('Use one layout for all colors?', '所有配色共用排版？')),
            content: Text(
              t(
                'Your draft started with the “$name” layout. Saving replaces all other saved layouts with this draft. Custom colors are kept.',
                '這次調整以「$name」的排版為起點。儲存後所有配色都會使用目前的排版，其他配色原有的排版將無法復原。自訂兩色會保留。',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(t('Keep editing', '返回調整')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(t('Merge & save', '合併並儲存')),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _finish() async {
    if (_saving) return;
    _timer?.cancel();
    if (_draft.encode() == widget.current.encode()) {
      Navigator.pop(context);
      return;
    }
    if (widget.current.needsMerge && !_confirmed) {
      _preview();
      _confirmed = await _confirmMerge();
      if (!_confirmed || !mounted) return;
    }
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

  void _snap(bool expanded) {
    setState(() {
      _dragging = false;
      _expansion = expanded ? 1 : 0;
    });
  }

  Widget _header(double travel) {
    final theme = Theme.of(context);
    final heading = _panel?.title(context) ?? t('Reading settings', '閱讀設定');
    final expanded = _expansion >= 0.5;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) => setState(() => _dragging = true),
      onVerticalDragUpdate: (event) {
        if (travel <= 0) return;
        setState(
          () => _expansion = (_expansion - event.delta.dy / travel).clamp(
            0.0,
            1.0,
          ),
        );
      },
      onVerticalDragEnd: (event) {
        final speed = event.primaryVelocity ?? 0;
        _snap(speed.abs() > 550 ? speed < 0 : _expansion >= 0.5);
      },
      onVerticalDragCancel: () => _snap(_expansion >= 0.5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: expanded
                    ? t('Collapse settings', '收合設定')
                    : t('Expand settings', '展開設定'),
                onPressed: () => _snap(!expanded),
                icon: Icon(expanded ? Icons.expand_more : Icons.expand_less),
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
    return PopScope<ReaderPreferences>(
      canPop: !_saving && _panel == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_saving && _panel != null) {
          setState(() => _panel = null);
        }
      },
      child: SafeArea(
        top: false,
        child: AbsorbPointer(
          absorbing: _saving,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final height = constraints.maxHeight;
              final minimum = 110 + MediaQuery.textScalerOf(context).scale(44);
              final short = (height * 0.35).clamp(
                minimum.clamp(0.0, height * 0.80),
                height,
              );
              final tall = (height * 0.70).clamp(short, height);
              final travel = tall - short;
              return Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    excludeFromSemantics: true,
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _snap(false),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: AnimatedContainer(
                      key: const ValueKey('reader-settings-panel'),
                      duration: _dragging
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      height: short + travel * _expansion,
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Material(
                        color: Theme.of(context).colorScheme.surface,
                        elevation: 6,
                        clipBehavior: Clip.antiAlias,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(22),
                        ),
                        child: Column(
                          children: [
                            _header(travel),
                            if (_saving)
                              const LinearProgressIndicator()
                            else
                              const Divider(height: 1),
                            if (_failed)
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  t(
                                    'Could not save. Retry or cancel.',
                                    '無法儲存，請重試或取消。',
                                  ),
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ),
                            Expanded(child: _controls()),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _controls() {
    final panel = _panel;
    return SingleChildScrollView(
      key: ValueKey(panel),
      primary: false,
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
          else
            ReaderStyleControls(
              panel: panel,
              draft: _draft,
              changed: _changed,
              endDrag: _preview,
            ),
          if (panel != StylePanel.colors)
            TextButton.icon(
              icon: const Icon(Icons.restart_alt),
              label: Text(t('Reset typography', '重置排版')),
              onPressed: () {
                _draft.resetTypography();
                _changed();
              },
            ),
          if ((panel == null || panel == StylePanel.colors) &&
              _draft.activeTheme == ReaderTheme.custom)
            TextButton.icon(
              icon: const Icon(Icons.palette_outlined),
              label: Text(t('Reset custom colors', '重置自訂配色')),
              onPressed: () {
                setState(_draft.resetCustomColors);
                _preview();
              },
            ),
        ],
      ),
    );
  }

  List<Widget> _topLevel() {
    final value = _style[Measure.fontSize]!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    void resize(double delta) {
      _draft.typography = _style.measure(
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
        t('All colors share one layout', '所有配色共用排版'),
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
    final sample = _draft.colorsFor(theme);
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
            if (selected) return;
            setState(() => _draft.activeTheme = theme);
            _preview();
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
