import 'package:flutter/material.dart';

import '../library_text.dart';
import '../series/import_plan.dart';
import '../series/series_index.dart';
import 'series_picker.dart';
import 'volume_editor.dart';

class ImportReview extends StatefulWidget {
  const ImportReview({super.key, required this.plan});
  final ImportPlan plan;
  @override
  State<ImportReview> createState() => _ImportReviewState();
}

class _ImportReviewState extends State<ImportReview> {
  final _selected = <String>{};
  ImportPlan get plan => widget.plan;
  String t(String en, String zh) => libraryText(context, en, zh);

  @override
  Widget build(BuildContext context) {
    final total = plan.selected, add = plan.active.length;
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: plan.groups.length + 1,
          itemBuilder: (context, i) => i == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t(
                        '$total selected · $add new',
                        '$total 本已選取 · 預計新增 $add 本',
                      ),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    _method(),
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
                            'Skipped · ${omitted.length}',
                            '已略過 · ${omitted.length}',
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
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(t('Cancel', '取消')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.library_add_outlined),
                  onPressed: plan.canImport
                      ? () => Navigator.pop(context, true)
                      : null,
                  label: Text(t('Confirm import', '確認匯入')),
                ),
              ),
            ],
          ),
        ),
      ),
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

  Widget _group(ImportGroup g) {
    final theme = Theme.of(context);
    final key = plan.destination(g);
    final existing = plan.existingCount(key);
    final count = g.items.length;
    final needsChoice = g.choice == null;
    final positions = g.items.map((i) => plan.preview.books[i.id]!.position);
    final main = positions.where((p) => p.number != null).length;
    final extras = positions.where((p) => p.isExtra).length;
    return Card(
      key: ValueKey(g.identity),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _method(g),
            Text(t('Target series', '目標系列'), style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            SeriesTargetButton(key, onPressed: () => _pick(g.items, g)),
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
            if (plan.conflicts(g))
              CheckboxListTile(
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
            if (count == 1)
              _volume(g.items.single, g)
            else
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                initiallyExpanded: needsChoice || plan.conflicts(g),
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
        if (item.conflictingExtras)
          Wrap(
            spacing: 8,
            children: [
              for (final option in [
                (t('Filename', '檔名'), item.fileExtra!.hint.value),
                (t('EPUB title', '書內書名'), item.titleExtra!.hint.value),
              ])
                OutlinedButton(
                  onPressed: () =>
                      setState(() => plan.setPosition(item, option.$2)),
                  child: Text('${option.$1}: ${option.$2.label}'),
                ),
            ],
          ),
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
