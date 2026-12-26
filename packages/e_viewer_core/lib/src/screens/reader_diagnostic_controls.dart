import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../library_text.dart';
import '../reader_diagnostics.dart';

class DiagnosticLauncher extends StatelessWidget {
  const DiagnosticLauncher({
    super.key,
    required this.selected,
    required this.onChange,
  });
  final TraceScenario? selected;
  final ValueChanged<TraceScenario?> onChange;

  @override
  Widget build(BuildContext context) {
    String t(String en, String zh) => libraryText(context, en, zh);
    if (!readerDiagnostics) return const SizedBox.shrink();
    final armed = selected != null;
    return IconButton(
      tooltip: armed
          ? t('Cancel recording', '取消記錄下一次閱讀')
          : t('Record next reading', '記錄下一次閱讀'),
      icon: Icon(
        armed ? Icons.cancel_outlined : Icons.monitor_heart_outlined,
        color: armed ? Theme.of(context).colorScheme.primary : null,
      ),
      onPressed: () async {
        if (armed) {
          onChange(null);
          return;
        }
        final chosen = await showDialog<TraceScenario>(
          context: context,
          builder: (dialog) => SimpleDialog(
            title: Text(t('Record next reading', '記錄下一次閱讀')),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: Text(
                  t(
                    'Use continuous scrolling. Test one crossing within 60 seconds. Tap the text, then the pulse icon to stop and review before leaving. Only relative events from this book session stay in memory. No book text or automatic upload.',
                    '請使用連續捲動，60 秒內測一次跨章。滑完點正文，再按心電圖圖示停止並查看。只在記憶體保留本次相對事件，不含書文、不自動上傳。離開或切到背景即清除。',
                  ),
                ),
              ),
              for (final option in TraceScenario.values)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(dialog, option),
                  child: Text(switch (option) {
                    TraceScenario.resume => t('Reopen at saved position', '續讀'),
                    TraceScenario.contents => t('Jump with contents', '目錄'),
                    TraceScenario.crossing => t(
                      'Scroll across chapters',
                      '自然跨章',
                    ),
                  }),
                ),
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog),
                child: Text(t('Cancel', '取消')),
              ),
            ],
          ),
        );
        if (context.mounted && chosen != null) onChange(chosen);
      },
    );
  }
}

/// The review is scoped to the reading route. A cleared session cannot be
/// restored by dismissing the dialog or resuming from the background.
class TraceReview extends StatefulWidget {
  const TraceReview({
    super.key,
    required this.scenario,
    required this.report,
    required this.clear,
  });
  final TraceScenario scenario;
  final ValueNotifier<ReaderTraceReport?> report;
  final VoidCallback clear;

  @override
  State<TraceReview> createState() => _TraceReviewState();
}

class _TraceReviewState extends State<TraceReview> {
  TraceResult? _result;
  TraceContact _contact = TraceContact.unknown;
  bool? _copied;

  @override
  Widget build(BuildContext context) {
    String t(String en, String zh) => libraryText(context, en, zh);
    return ValueListenableBuilder<ReaderTraceReport?>(
      valueListenable: widget.report,
      builder: (context, report, _) {
        if (report == null) {
          return AlertDialog(
            title: Text(t('Recording cleared', '記錄已清除')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(t('Close', '關閉')),
              ),
            ],
          );
        }
        final preview = _result == null
            ? null
            : report.preview(widget.scenario, _result!, _contact);
        return AlertDialog(
          scrollable: true,
          title: Text(t('Scroll report', '捲動診斷')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('What happened?', '剛才發生什麼事？')),
              Wrap(
                spacing: 6,
                children: [
                  for (final result in TraceResult.values)
                    ChoiceChip(
                      label: Text(switch (result) {
                        TraceResult.jumped => t('Jumped', '剛才跳了'),
                        TraceResult.normal => t('Normal', '正常'),
                        TraceResult.stalled => t('Stalled or blank', '停住或空白'),
                      }),
                      selected: result == _result,
                      onSelected: (_) => setState(() {
                        _result = result;
                        _copied = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(t('Finger at that moment', '當時手指狀態')),
              Wrap(
                spacing: 6,
                children: [
                  for (final contact in TraceContact.values)
                    ChoiceChip(
                      label: Text(switch (contact) {
                        TraceContact.held => t('Touching', '仍按著'),
                        TraceContact.released => t('Released', '已放手'),
                        TraceContact.unknown => t('Unsure', '不確定'),
                      }),
                      selected: contact == _contact,
                      onSelected: (_) => setState(() {
                        _contact = contact;
                        _copied = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                t(
                  '${report.events} events · ${report.writes} writes · ${report.dropped} omitted',
                  '${report.events} 筆事件 · ${report.writes} 次寫入 · ${report.dropped} 筆已截斷',
                ),
              ),
              if (preview != null) ...[
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(t('Preview summary', '預覽摘要')),
                  children: [
                    SizedBox(
                      height: 132,
                      child: SingleChildScrollView(
                        child: Text(
                          preview,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  t(
                    'The system manages clipboard data. Leaving clears the in-app copy only.',
                    '剪貼簿由系統管理，離開只會清除 App 內的摘要。',
                  ),
                ),
                if (_copied != null)
                  Text(
                    _copied! ? t('Copied', '已複製') : t('Could not copy', '複製失敗'),
                  ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                widget.clear();
                Navigator.pop(context);
              },
              child: Text(t('Clear', '清除')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('Close', '關閉')),
            ),
            FilledButton(
              onPressed: preview == null
                  ? null
                  : () async {
                      if (widget.report.value != report) return;
                      try {
                        await Clipboard.setData(ClipboardData(text: preview));
                        if (mounted) setState(() => _copied = true);
                      } on Object {
                        if (mounted) setState(() => _copied = false);
                      }
                    },
              child: Text(t('Copy summary', '複製摘要')),
            ),
          ],
        );
      },
    );
  }
}
