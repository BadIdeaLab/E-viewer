import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/library_database.dart';
import '../data/library_repository.dart';
import '../library_model.dart';
import '../library_text.dart';
import '../reader_diagnostics.dart';
import 'reader_diagnostic_controls.dart';
import '../series/import_plan.dart';
import '../series/series_index.dart';
import '../series/shelf_entries.dart';
import 'series_detail.dart';
import 'volume_editor.dart';
import 'import_review.dart';
import 'book_editor.dart';
import 'library_reader_screen.dart';

class LibraryShelf extends StatefulWidget {
  const LibraryShelf({super.key, this.series});
  final SeriesKey? series;
  @override
  State<LibraryShelf> createState() => _LibraryShelfState();
}

class _LibraryShelfState extends State<LibraryShelf>
    with WidgetsBindingObserver {
  bool _opening = false;
  final _search = TextEditingController();
  @override
  void initState() {
    super.initState();
    _search.text = context.read<LibraryModel>().query;
    if (readerDiagnostics) WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      context.read<LibraryModel>().consumeTrace();
    }
  }

  @override
  void dispose() {
    if (readerDiagnostics) WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  String t(String en, String zh) => libraryText(context, en, zh);
  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) _message('${t('Operation failed', '操作失敗')}: $error');
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<void> _import() async {
    final model = context.read<LibraryModel>();
    if (model.busy) return;
    model.change(() => model.busy = true);
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['epub'],
        allowMultiple: true,
      );
      if (result == null || !mounted) return;
      final plan = await ImportPlan.scan(
        result.files.map((p) => (name: p.name, path: p.path)),
        model.books,
        model.overrides,
        origin: widget.series,
      );
      if (!mounted) return;
      final confirmed = await Navigator.of(
        context,
      ).push<bool>(MaterialPageRoute(builder: (_) => ImportReview(plan: plan)));
      if (confirmed != true || !mounted) return;
      final report = await plan.commit(model.repository);
      if (!mounted) return;
      final n = report.added, d = report.skipped, f = report.failures.length;
      _message(
        t(
          'Imported $n · Duplicates $d · Failed $f',
          '匯入 $n 本 · 重複 $d 本 · 失敗 $f 本',
        ),
      );
      if (f > 0) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(t('Import failed', '匯入失敗')),
            content: SingleChildScrollView(
              child: Text(report.failures.join('\n')),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(t('Close', '關閉')),
              ),
            ],
          ),
        );
      }
    } on ReviewChanged {
      if (mounted) {
        _message(
          t(
            'Files or library changed. Review this import again.',
            '檔案或書庫已變更，請重新選檔並核對匯入內容。',
          ),
        );
      }
    } finally {
      try {
        if (Platform.isAndroid || Platform.isIOS) {
          await FilePicker.clearTemporaryFiles();
        }
      } finally {
        model.change(() => model.busy = false);
      }
    }
  }

  void _openSeries(SeriesKey key, LibraryModel model) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: model,
          child: LibraryShelf(series: key),
        ),
      ),
    );
  }

  Future<void> _open(LocalBook book) async {
    if (_opening) return;
    _opening = true;
    final model = context.read<LibraryModel>();
    final scenario = model.consumeTrace();
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LibraryReaderScreen(
            book: book,
            repository: model.repository,
            scenario: scenario,
          ),
        ),
      );
    } finally {
      _opening = false;
    }
  }

  Future<void> _manage(LocalBook book) async {
    final model = context.read<LibraryModel>();
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(book.title),
              subtitle: Text(
                [
                  _author(book.author),
                  ...model.categories(book.id).map((c) => c.name),
                ].join(' · '),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(t('Edit details & collections', '編輯書籍與分類')),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: Text(
                book.completedAt == null
                    ? t('Mark as completed', '標記為已讀完')
                    : t('Mark as not completed', '取消已讀完'),
              ),
              onTap: () => Navigator.pop(context, 'complete'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(t('Delete book', '刪除書籍')),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'edit') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => BookEditor(book: book, model: model),
        ),
      );
    } else if (action == 'complete') {
      await model.repository.markCompleted(book, book.completedAt == null);
    } else if (action == 'delete') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(t('Delete book?', '刪除書籍？')),
          content: Text(book.title),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t('Cancel', '取消')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t('Delete', '刪除')),
            ),
          ],
        ),
      );
      if (confirm == true) await model.repository.deleteBook(book);
    }
  }

  Future<void> _collections() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<LibraryModel>(),
      child: const CollectionManager(),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>();
    final series = widget.series;
    final members = series == null
        ? const <LocalBook>[]
        : model.volumes(series);
    if (series != null && members.isEmpty && !model.busy) {
      // An editor can remove the last member while covering this route.
      final route = ModalRoute.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            route?.isCurrent == true &&
            !model.busy &&
            model.volumes(series).isEmpty) {
          Navigator.of(context).maybePop();
        }
      });
    }
    return PopScope(
      canPop: !model.busy,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: series != null,
          title: Text(
            series == null ? t('Library', '書庫') : t('Series details', '系列詳情'),
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            if (readerDiagnostics)
              DiagnosticLauncher(
                selected: model.nextTrace,
                onChange: (next) => model.change(() => model.nextTrace = next),
              ),
            if (series == null)
              IconButton(
                tooltip: t('Collections', '管理分類'),
                onPressed: model.busy ? null : () => _guard(_collections),
                icon: const Icon(Icons.folder_outlined),
              ),
            if (series == null)
              IconButton(
                tooltip: t('Change view', '切換檢視'),
                onPressed: model.busy ? null : () => _guard(model.toggleView),
                icon: Icon(
                  model.grid ? Icons.view_list_outlined : Icons.grid_view,
                ),
              ),
            IconButton(
              tooltip: t('Import EPUB', '匯入 EPUB'),
              onPressed: model.busy ? null : () => _guard(_import),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        body: series == null
            ? _shelfBody(model)
            : SafeArea(
                top: false,
                child: SeriesDetail(
                  series: series,
                  model: model,
                  members: members,
                  onOpen: (book) => _guard(() => _open(book)),
                  onManage: (book) => _guard(() => _manage(book)),
                ),
              ),
      ),
    );
  }

  Widget _shelfBody(LibraryModel model) {
    final entries = model.entries;
    final continuing = model.continuing;
    final count = entries.fold<int>(0, (n, e) => n + e.matches.length);
    final grouped = entries.where((e) => e.series != null).length;
    final singles = entries.length - grouped;
    final showContinue =
        model.query.isEmpty &&
        model.collection == null &&
        !model.unclassified &&
        model.filter == ReadingFilter.all;
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (model.busy)
          const SliverToBoxAdapter(child: LinearProgressIndicator()),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _filters(model),
                const SizedBox(height: 12),
                if (continuing != null && showContinue) ...[
                  Text(
                    t('Continue reading', '繼續閱讀'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  _bookTile(continuing, model),
                  const SizedBox(height: 12),
                ],
                Text(
                  grouped == 0
                      ? t(_bookCount(count), '書庫 · $count')
                      : t(
                          '$grouped series · $singles standalone · ${_bookCount(count)}',
                          '$grouped 個系列 · $singles 本單行本 · 共 $count 本',
                        ),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ),
        if (entries.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  model.books.isEmpty
                      ? t(
                          'Import your EPUB books to start reading.',
                          '匯入自己的 EPUB，開始建立書庫。',
                        )
                      : t('No matching books', '沒有符合條件的書籍'),
                ),
              ),
            ),
          ),
        if (model.grid)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) {
                final columns = (constraints.crossAxisExtent / 144)
                    .floor()
                    .clamp(1, 6);
                return SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => _entry(entries[i], model),
                    childCount: entries.length,
                  ),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisExtent:
                        328 +
                        (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(
                              0,
                              56,
                            ) *
                            8,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                  ),
                );
              },
            ),
          ),
        if (!model.grid)
          SliverList.builder(
            itemCount: entries.length,
            itemBuilder: (_, i) => _entry(entries[i], model),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  String _bookCount(int n) => n == 1 ? '1 book' : '$n books';

  String _counts(int n, int total) => n < total
      ? t('$n of $total match', '符合 $n／共 $total 本')
      : t(_bookCount(total), '共 $total 本');

  String _author(String author) =>
      author.isEmpty ? t('Unknown author', '未知作者') : author;

  Widget _filters(LibraryModel model) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextField(
        controller: _search,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: t('Title, author, series or collection', '搜尋書名、作者、系列或分類'),
          suffixIcon: model.query.isEmpty
              ? null
              : IconButton(
                  tooltip: t('Clear search', '清除搜尋'),
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _search.clear();
                    model.change(() => model.query = '');
                  },
                ),
        ),
        onChanged: (value) => model.change(() => model.query = value),
      ),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<ShelfMode>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 4),
          ),
          selected: {model.mode},
          onSelectionChanged: (values) =>
              _guard(() => model.setMode(values.single)),
          segments: [
            ButtonSegment(
              value: ShelfMode.series,
              label: Text(t('Series', '系列模式')),
            ),
            ButtonSegment(
              value: ShelfMode.books,
              label: Text(t('All titles', '全部書籍')),
            ),
            ButtonSegment(
              value: ShelfMode.collections,
              label: Text(t('Collections', '自訂分類')),
            ),
          ],
        ),
      ),
      const SizedBox(height: 4),
      if (model.mode == ShelfMode.collections)
        TextButton.icon(
          icon: const Icon(Icons.create_new_folder_outlined),
          onPressed: model.busy ? null : () => _guard(_collections),
          label: Text(t('Manage collections', '管理分類')),
        ),
      if (model.collections.isNotEmpty ||
          model.mode == ShelfMode.collections ||
          model.unclassified)
        _collectionFilters(model),
      Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [
          DropdownButton<LibrarySort>(
            value: model.sort,
            onChanged: (value) {
              if (value != null) {
                _guard(() => model.setSort(value));
              }
            },
            items: [
              for (final sort in LibrarySort.values)
                DropdownMenuItem(
                  value: sort,
                  child: Text(switch (sort) {
                    LibrarySort.recent => t('Recently read', '最近閱讀'),
                    LibrarySort.imported => t('Recently imported', '最近匯入'),
                    LibrarySort.title => t('Title', '書名'),
                    LibrarySort.author => t('Author', '作者'),
                    LibrarySort.progress => t('Progress', '閱讀進度'),
                  }),
                ),
            ],
          ),
          DropdownButton<ReadingFilter>(
            value: model.filter,
            onChanged: (value) {
              if (value != null) {
                model.change(() => model.filter = value);
              }
            },
            items: [
              for (final filter in ReadingFilter.values)
                DropdownMenuItem(
                  value: filter,
                  child: Text(switch (filter) {
                    ReadingFilter.all => t('All books', '全部狀態'),
                    ReadingFilter.unread => t('Not started', '未開始'),
                    ReadingFilter.reading => t('Reading', '閱讀中'),
                    ReadingFilter.completed => t('Completed', '已讀完'),
                  }),
                ),
            ],
          ),
        ],
      ),
    ],
  );

  Widget _collectionFilters(LibraryModel model) {
    final wrap = model.mode == ShelfMode.collections;
    final chips = [
      _category(model, t('All collections', '全部分類'), null),
      if (wrap || model.unclassified)
        _category(model, t('Unclassified', '未分類'), null, unclassified: true),
      for (final c in model.collections) _category(model, c.name, c.id),
    ];
    if (wrap) return Wrap(runSpacing: 4, children: chips);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: chips),
    );
  }

  Widget _category(
    LibraryModel model,
    String label,
    int? id, {
    bool unclassified = false,
  }) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: model.collection == id && model.unclassified == unclassified,
      onSelected: (selected) => model.selectCollection(
        selected ? id : null,
        uncategorized: selected && unclassified,
      ),
    ),
  );

  Widget _entry(ShelfEntry entry, LibraryModel model) {
    final key = entry.series;
    if (key == null) {
      return model.grid
          ? _bookCard(entry.all.first, model)
          : _bookTile(entry.all.first, model);
    }
    final n = entry.all.length;
    final done = entry.finished;
    final stats = t('$done of $n finished', '已讀完 $done／$n 本');
    final count = _counts(entry.matches.length, n);
    final title = key.name;
    final author = _author(key.author);
    final covers = entry.all.where((b) => b.coverPath != null).take(3).toList();
    if (covers.isEmpty) covers.add(entry.all.first);
    final stack = Stack(
      fit: StackFit.expand,
      children: [
        for (var i = covers.length - 1; i >= 0; i--)
          Positioned(
            left: i * (model.grid ? 12.0 : 5.0),
            right: (covers.length - 1 - i) * (model.grid ? 12.0 : 5.0),
            top: i * 4.0,
            bottom: (covers.length - 1 - i) * 4.0,
            child: Align(
              child: AspectRatio(
                aspectRatio: 0.7,
                child: Material(
                  clipBehavior: Clip.antiAlias,
                  borderRadius: BorderRadius.circular(8),
                  elevation: 3,
                  child: _cover(covers[i], model),
                ),
              ),
            ),
          ),
      ],
    );
    final open = model.busy ? null : () => _openSeries(key, model);
    final label = t('Series', '系列');
    return Semantics(
      button: true,
      label: '$label · $title · $author · $count · $stats',
      onTap: open,
      excludeSemantics: true,
      child: !model.grid
          ? ListTile(
              onTap: open,
              leading: SizedBox(width: 52, height: 64, child: stack),
              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('$author\n$count · $stats'),
              isThreeLine: true,
              trailing: const Icon(Icons.chevron_right),
            )
          : Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: open,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: stack),
                      const SizedBox(height: 10),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(
                        author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.collections_bookmark_outlined,
                            size: 16,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              count,
                              style: Theme.of(context).textTheme.labelLarge,
                              maxLines: 2,
                            ),
                          ),
                        ],
                      ),
                      Text(stats, style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: done / n,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  String _volumeLabel(LocalBook book, LibraryModel model) {
    final info = model.index.books[book.id];
    if (info?.key == null) return '';
    return [
      positionText(context, info!.position),
      if (model.index.duplicates.contains(book.id)) t('Duplicate', '卷次重複'),
    ].join(' · ');
  }

  Widget _cover(
    LocalBook book,
    LibraryModel model, {
    double? width,
    double? height,
  }) {
    final fallback = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.menu_book_outlined, size: 40)),
    );
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: book.coverPath == null
            ? fallback
            : Image.file(
                model.repository.file(book.coverPath!),
                cacheWidth: width == null ? 480 : 144,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }

  Widget _bookTile(LocalBook book, LibraryModel model) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    leading: _cover(book, model, width: 48, height: 68),
    title: Text(book.title, maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: Text(
      [
        _author(book.author),
        model.index.books[book.id]?.key?.name ?? '',
        _volumeLabel(book, model),
        _status(book),
        model.categories(book.id).map((c) => c.name).join(' · '),
      ].where((s) => s.isNotEmpty).join('\n'),
    ),
    isThreeLine: true,
    onTap: model.busy ? null : () => _guard(() => _open(book)),
    onLongPress: model.busy ? null : () => _guard(() => _manage(book)),
    trailing: IconButton(
      tooltip: t('Manage book', '管理書籍'),
      icon: const Icon(Icons.more_vert),
      onPressed: model.busy ? null : () => _guard(() => _manage(book)),
    ),
  );
  String _status(LocalBook b) => b.completedAt != null
      ? t('Completed', '已讀完')
      : b.lastReadAt == null
      ? t('Not started', '未開始')
      : '${(b.progress * 100).round()}%';
  Widget _bookCard(LocalBook book, LibraryModel model) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: model.busy ? null : () => _guard(() => _open(book)),
      onLongPress: model.busy ? null : () => _guard(() => _manage(book)),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: _cover(book, model),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              book.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(
              _author(book.author),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              [
                _volumeLabel(book, model),
                ...model.categories(book.id).map((c) => c.name),
              ].where((s) => s.isNotEmpty).join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Row(
              children: [
                Expanded(child: Text(_status(book))),
                SizedBox(
                  height: 32,
                  width: 32,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: t('Manage book', '管理書籍'),
                    icon: const Icon(Icons.more_horiz),
                    onPressed: model.busy
                        ? null
                        : () => _guard(() => _manage(book)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
