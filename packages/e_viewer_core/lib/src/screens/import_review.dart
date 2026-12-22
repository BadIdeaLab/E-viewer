import 'package:flutter/material.dart';

import '../library_text.dart';
import '../series/import_plan.dart';
import '../series/series_index.dart';
import 'import_review_guide.dart';
import 'series_picker.dart';
import 'volume_editor.dart';

class ImportReview extends StatefulWidget {
  const ImportReview({super.key, required this.plan});
  final ImportPlan plan;
  @override
  State<ImportReview> createState() => _ImportReviewState();
}

class _ImportReviewState extends State<ImportReview> {
  final _guide = ImportReviewGuide();
  ReviewTarget? _visited;

  @override
  void dispose() {
    _guide.dispose();
    super.dispose();
  }

  final _selected = <String>{};
  ImportPlan get plan => widget.plan;
  String t(String en, String zh) => libraryText(context, en, zh);

  @override
  Widget build(BuildContext context) {
    final todo = plan.pendingReviews.toList();
    _guide.update(todo.firstOrNull);
    final add = plan.active.length;
    final omitted = plan.items.where((i) => i.omitted);
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Review import', '確認匯入書籍')),
        actions: [
          if (_selected.isNotEmpty)
            TextButton(
              onPressed: () => _pick(
                plan.active.where((i) => _selected.contains(i.id)).toList(),
              ),
              child: Text(
                t('Assign (${_selected.length})', '指定 (${_selected.length})'),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView.builder(
          controller: _guide.scroll,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: plan.groups.length + 1,
          itemBuilder: (context, i) => i == 0
              ? Column(
                  key: _guide.header,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _summary(todo.length, add, omitted.length),
                    if (plan.items.isNotEmpty) _method(),
                    if (_selected.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => _pick(
                          plan.active
                              .where((i) => _selected.contains(i.id))
                              .toList(),
                        ),
                        icon: const Icon(Icons.drive_file_move_outline),
                        label: Text(
                          t(
                            'Assign ${_selected.length} selected',
                            '指定已選 ${_selected.length} 本的系列',
                          ),
                        ),
                      ),
                    if (omitted.isNotEmpty)
                      ExpansionTile(
                        title: Text(
                          t(
                            'Manually skipped · ${omitted.length}',
                            '手動略過 · ${omitted.length}',
                          ),
                        ),
                        children: [
                          for (final i in omitted)
                            ListTile(
                              title: Text(i.name),
                              trailing: IconButton(
                                tooltip: t('Restore', '還原'),
                                icon: const Icon(Icons.undo),
                                onPressed: () =>
                                    setState(() => plan.omit(i, false)),
                              ),
                            ),
                        ],
                      ),
                    if (plan.skipped.isNotEmpty)
                      _issues(
                        t('Duplicates (skipped)', '重複（略過）'),
                        plan.skipped,
                      ),
                    if (plan.invalid.isNotEmpty)
                      _issues(t('Unreadable files', '無法讀取'), plan.invalid),
                    const SizedBox(height: 12),
                  ],
                )
              : _group(plan.groups[i - 1]),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.all(12),
        child: _actions(todo, add),
      ),
    );
  }

  String _groups(int n) => n == 1 ? '1 group' : '$n groups';

  Widget _summary(int pending, int add, int omitted) {
    final total = plan.selected;
    final skipped = plan.skipped.length + omitted;
    final failed = plan.invalid.length;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final needsReview = pending > 0;
    final message = needsReview
        ? t('${_groups(pending)} to review', '還有 $pending 組需要確認')
        : add == 0
        ? t('No new books to import', '沒有可新增的書籍')
        : t('Ready to import', '可以匯入');
    final stats = [
      t('$total selected', '已選 $total 本'),
      t('$add new', '預計新增 $add 本'),
      if (skipped > 0) t('$skipped skipped', '已略過 $skipped 本'),
      if (failed > 0) t('$failed unreadable', '無法讀取 $failed 本'),
    ];
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: needsReview
              ? colors.errorContainer
              : colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    needsReview
                        ? Icons.error_outline
                        : add == 0
                        ? Icons.info_outline
                        : Icons.check_circle_outline,
                    color: needsReview
                        ? colors.onErrorContainer
                        : colors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      message,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: needsReview
                            ? colors.onErrorContainer
                            : colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                stats.join(' · '),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: needsReview
                      ? colors.onErrorContainer
                      : colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actions(List<ReviewTarget> todo, int add) {
    void cancel() => Navigator.pop(context, false);
    if (add == 0) {
      return OutlinedButton.icon(
        onPressed: cancel,
        icon: const Icon(Icons.arrow_back),
        label: Text(t('Back', '返回')),
      );
    }

    final first = todo.firstOrNull;
    final count = todo.length;
    final next = _visited != null && _visited != first;
    final String label;
    final VoidCallback onPressed;
    if (first != null) {
      label = next
          ? t('Next review (${_groups(count)})', '下一個待確認（$count 組）')
          : t('Review now (${_groups(count)})', '前往確認（$count 組）');
      onPressed = () {
        _visited = first;
        _guide.reveal(plan);
      };
    } else {
      label = t(
        'Confirm import ($add ${add == 1 ? 'book' : 'books'})',
        '確認匯入（$add 本）',
      );
      onPressed = () {
        if (plan.canImport) Navigator.pop(context, true);
      };
    }

    return Row(
      children: [
        TextButton(onPressed: cancel, child: Text(t('Cancel', '取消'))),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.icon(
            onPressed: onPressed,
            icon: Icon(
              first == null ? Icons.library_add_outlined : Icons.manage_search,
            ),
            label: Text(label, textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }

  Widget _issues(String title, List<String> files) => ExpansionTile(
    title: Text('$title · ${files.length}'),
    children: [for (final file in files) ListTile(title: Text(file))],
  );

  String _mode(Detection d) => switch (d) {
    Detection.automatic => t('Automatic', '自動辨識'),
    Detection.filename => t('Filename', '依檔名'),
    Detection.metadata => t('EPUB metadata', '依 EPUB 書目'),
    Detection.manual => t('Manual', '手動指定'),
  };

  Widget _method([ImportGroup? group]) => DropdownButton<Detection>(
    isExpanded: true,
    value: group?.mode ?? plan.mode,
    selectedItemBuilder: (context) => [
      for (final d in Detection.values)
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '${group == null ? t('Batch', '整批辨識') : t('Group', '本組辨識')} · ${_mode(d)}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ],
    items: [
      for (final d in Detection.values)
        DropdownMenuItem(value: d, child: Text(_mode(d))),
    ],
    onChanged: (next) {
      if (next != null) setState(() => plan.changeMode(next, group: group));
    },
  );

  Future<void> _pick(List<ImportItem> items, [ImportGroup? g]) async {
    final authors = {
      for (final i in items) i.book.author,
      if (g != null) g.author,
    }.toList()..sort();
    final result = await pickSeries(
      context,
      existing: plan.targets,
      author: g?.author ?? authors.first,
      authors: authors,
      detected: g?.suggested ?? plan.preview.books[items.first.id]?.key,
      origin: plan.origin,
    );
    if (result != null && mounted) {
      setState(() {
        plan.assign(items, result);
        _selected.removeAll(items.map((i) => i.id));
      });
    }
  }

  Widget _review(ImportGroup g) {
    final candidate = g.suggested;
    final authors = {for (final item in g.items) item.book.author};
    final multiple =
        candidate != null &&
        plan.targets.keys
                .where(
                  (k) =>
                      normalizeSeries(k.name) ==
                      normalizeSeries(candidate.name),
                )
                .length >
            1;
    final canAccept =
        candidate != null &&
        !multiple &&
        !g.items.any((item) => item.conflictingExtras) &&
        !g.issues.contains(ReviewIssue.manual) &&
        !g.issues.contains(ReviewIssue.origin);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final issue in g.issues)
          Text(switch (issue) {
            ReviewIssue.origin => t('Target mismatch. Detected:', '目標不符，辨識結果：'),
            ReviewIssue.author => t(
              'Authors differ or are missing. Confirm the series author.',
              '作者不同或缺漏，請核對系列比對作者。',
            ),
            ReviewIssue.source => t(
              'Filename and book suggest different series.',
              '檔名與書內系列不一致。',
            ),
            ReviewIssue.position => t(
              'Volume information differs. Review the proposed labels.',
              '檔名和書目卷次不同，請核對建議標籤。',
            ),
            ReviewIssue.custom => t(
              'Only part of the series name matches. Confirm these extras.',
              '僅符合部分系列名稱，請核對這組番外。',
            ),
            ReviewIssue.ambiguous => t(
              'Ambiguous collection or position.',
              '書內有多種系列或卷次無法判定。',
            ),
            ReviewIssue.target => t(
              'Check the proposed series before merging.',
              '請核對系列再合併。',
            ),
            ReviewIssue.manual => t(
              'Choose a target or keep standalone.',
              '請指定系列或保持單行本。',
            ),
          }, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (g.issues.contains(ReviewIssue.origin))
          SeriesTargetLabel(g.detected),
        Wrap(
          spacing: 8,
          children: [
            if (canAccept)
              FilledButton.tonal(
                onPressed: () async {
                  var target = candidate;
                  if (authors.length > 1 &&
                      !plan.existing.containsKey(target) &&
                      !(g.issues.contains(ReviewIssue.custom) &&
                          plan.targets.containsKey(target))) {
                    final author = await showDialog<String>(
                      context: context,
                      builder: (c) => SimpleDialog(
                        title: Text(t('Series author', '系列比對作者')),
                        children: [
                          for (final name in authors.toList()..sort())
                            SimpleDialogOption(
                              onPressed: () => Navigator.pop(c, name),
                              child: Text(
                                name.isEmpty
                                    ? t('Unknown author', '未知作者')
                                    : name,
                              ),
                            ),
                        ],
                      ),
                    );
                    if (author == null || !mounted) return;
                    target = SeriesKey(candidate.name, author);
                  }
                  setState(() => plan.choose(g, SeriesChoice.manual(target)));
                },
                child: Text(t('Confirm series', '確認同系列')),
              ),
            if (g.mode != Detection.metadata)
              TextButton(
                onPressed: () => setState(
                  () => plan.changeMode(Detection.metadata, group: g),
                ),
                child: Text(t('Use book groups', '依書目分開處理')),
              ),
            TextButton(
              onPressed: () => _pick(g.items, g),
              child: Text(t('Change target', '更改目標')),
            ),
          ],
        ),
      ],
    );
  }

  Widget _required(ReviewStep step) {
    final theme = Theme.of(context);
    final instruction = switch (step) {
      ReviewStep.series => t(
        'Choose a target series or keep standalone.',
        '請選擇目標系列或保留為單行本',
      ),
      ReviewStep.extra => t(
        'Choose an extra title for each flagged book.',
        '請為標示的書籍選擇番外名稱',
      ),
      ReviewStep.duplicates => t(
        'Keep both editions or edit the volume?',
        '同卷是否仍要保留？也可以修改卷次',
      ),
    };
    return Row(
      children: [
        Icon(Icons.error_outline, color: theme.colorScheme.error),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${t('Review required', '需要確認')} · $instruction',
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ),
      ],
    );
  }

  Widget _group(ImportGroup g) {
    final theme = Theme.of(context);
    final key = plan.destination(g);
    final existing = plan.existingCount(key);
    final count = g.items.length;
    final target = plan.reviewTarget(g);
    final needsChoice = g.pending;
    final duplicate = plan.conflicts(g);
    final positions = g.items.map((i) => plan.preview.books[i.id]!.position);
    final main = positions.where((p) => p.number != null).length;
    final extras = positions.where((p) => p.isExtra).length;
    return Card(
      key: _guide.rowKey(g),
      shape: target == null
          ? null
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: theme.colorScheme.error, width: 2),
            ),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (target != null) _required(target.step),
            _method(g),
            Text(t('Target series', '目標系列'), style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            _guide.action(
              g,
              ReviewStep.series,
              (focus) => SeriesTargetButton(
                key,
                focusNode: focus,
                onPressed: () => _pick(g.items, g),
              ),
            ),
            if (needsChoice)
              _review(g)
            else if (key != null && existing == 0)
              Text(
                plan.inferredFromTitles(g)
                    ? t('New series · Detected from title', '依書名自動辨識（新系列）')
                    : t('New series · $count new', '新系列 · 本組新增 $count 本'),
              )
            else if (key != null)
              Text(
                t(
                  '$existing in library · $count new',
                  '已有 $existing 本 · 本組新增 $count 本',
                ),
              ),
            if (count > 1 || needsChoice)
              Text(
                t(
                  '$existing existing · $main main · $extras extras · ${count - main - extras} unnumbered',
                  '已有 $existing 本 · 正篇 $main · 番外 $extras · 未指定 ${count - main - extras}',
                ),
              ),
            if (duplicate && !needsChoice)
              _guide.action(
                g,
                ReviewStep.duplicates,
                (focus) => CheckboxListTile(
                  focusNode: focus,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    t(
                      'Duplicate volume or extra. Keep both editions.',
                      '卷號或番外名稱重複，確認保留不同版本',
                    ),
                  ),
                  value: g.keepConflicts,
                  onChanged: (v) => setState(() => g.keepConflicts = v == true),
                ),
              ),
            if (duplicate && needsChoice)
              Text(
                t(
                  'Duplicate volume or extra. Check after assigning.',
                  '卷號或番外名稱重複，完成上方確認後再核對。',
                ),
              ),
            if (count == 1)
              _volume(g.items.single, g)
            else
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                controller: _guide.expansion(g),
                expansionAnimationStyle: AnimationStyle.noAnimation,
                initiallyExpanded: needsChoice || duplicate,
                title: Text(t('Review $count books', '核對 $count 本書')),
                children: [for (final item in g.items) _volume(item, g)],
              ),
          ],
        ),
      ),
    );
  }

  Widget _volume(ImportItem item, ImportGroup group) {
    final book = item.book;
    final info = plan.preview.books[item.id]!;
    final hint = item.hint;
    final selected = _selected.contains(item.id);
    final duplicate = plan.preview.duplicates.contains(item.id);
    final details = [
      if (info.position != unnumbered) positionText(context, info.position),
      if (book.author.isNotEmpty) book.author,
      seriesSourceText(context, info.source),
      if (duplicate) t('Duplicate', '卷次重複'),
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Checkbox(
              value: selected,
              onChanged: (v) => setState(() {
                if (selected) {
                  _selected.remove(item.id);
                } else {
                  _selected.add(item.id);
                }
              }),
            ),
            Expanded(
              child: Text(
                book.title,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            PopupMenuButton<String>(
              tooltip: t('Book options', '單冊選項'),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'move',
                  child: Text(t('Change series', '改選系列')),
                ),
                PopupMenuItem(
                  value: 'solo',
                  child: Text(t('Keep standalone', '保持單行本')),
                ),
                PopupMenuItem(
                  value: 'skip',
                  child: Text(t('Skip this book', '略過此書')),
                ),
              ],
              onSelected: (action) {
                if (action == 'move') {
                  _pick([item]);
                  return;
                }
                setState(() {
                  _selected.remove(item.id);
                  if (action == 'skip') {
                    plan.omit(item, true);
                  } else {
                    plan.assign([item], const SeriesChoice.standalone());
                  }
                });
              },
            ),
          ],
        ),
        Text(details),
        if (item.suggestion case final match?
            when match.shortened && item.edited == null)
          Text(t('Shared prefix: ${match.cut}', '共同前綴：${match.cut}')),
        if (item.conflictingExtras) ...[
          Text(
            t('Choose an extra title', '請選擇番外名稱'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          Wrap(
            spacing: 8,
            children: [
              _guide.action(
                group,
                ReviewStep.extra,
                (focus) => OutlinedButton(
                  focusNode: focus,
                  onPressed: () => setState(
                    () => plan.setPosition(item, item.fileExtra!.hint.value),
                  ),
                  child: Text(
                    '${t('Filename', '檔名')}: ${item.fileExtra!.hint.value.label}',
                  ),
                ),
                itemId: item.id,
              ),
              OutlinedButton(
                onPressed: () => setState(
                  () => plan.setPosition(item, item.titleExtra!.hint.value),
                ),
                child: Text(
                  '${t('EPUB title', '書內書名')}: ${item.titleExtra!.hint.value.label}',
                ),
              ),
            ],
          ),
        ],
        TextButton.icon(
          onPressed: () async {
            final choice = await editPosition(
              context,
              info.position,
              suggestion: item.suggestion?.hint.value.label,
            );
            if (choice != null && mounted) {
              setState(() => plan.setPosition(item, choice.value));
            }
          },
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: Text(t('Edit volume', '編輯卷次')),
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          initiallyExpanded: group.pending || duplicate,
          title: Text(t('Compare sources', '比對來源')),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                [
                  t('File: ${item.name}', '檔名：${item.name}'),
                  if (hint != null)
                    '${hint.prefix} · ${positionText(context, hint.value)}',
                  if (item.titleExtra case final title?)
                    t(
                      'Book: ${title.hint.value.label}',
                      '書名候選：${title.hint.value.label}',
                    ),
                  if (book.titleFromFile)
                    t('Missing book title', '書內缺少書名，使用檔名顯示'),
                  if (book.author.isEmpty) t('Unknown author', '未知作者'),
                  if (book.series.isNotEmpty)
                    t('EPUB series: ${book.series}', '書內系列：${book.series}'),
                  if (book.position != null)
                    t(
                      'EPUB position: ${book.position}',
                      '書內卷序：${book.position}',
                    ),
                  if (item.warning != null) item.warning!,
                ].join('\n'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
