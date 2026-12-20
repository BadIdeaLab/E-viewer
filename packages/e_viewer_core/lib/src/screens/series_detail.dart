import 'package:flutter/material.dart';

import '../data/library_database.dart';
import '../library_model.dart';
import '../library_text.dart';
import '../series/series_index.dart';
import '../series/shelf_entries.dart';
import 'volume_editor.dart';

enum _Section {
  main,
  extras,
  unknown;

  static _Section of(Volume position) => position.number != null
      ? main
      : position.isExtra
      ? extras
      : unknown;

  String heading(BuildContext context) => switch (this) {
    main => libraryText(context, 'Main volumes', '正篇'),
    extras => libraryText(context, 'Extras', '番外'),
    unknown => libraryText(context, 'Unnumbered', '卷次未定'),
  };
}

/// The parent owns navigation and edits. Only the filter override is local.
class SeriesDetail extends StatefulWidget {
  const SeriesDetail({
    super.key,
    required this.series,
    required this.model,
    required this.members,
    required this.onOpen,
    required this.onManage,
  });

  final SeriesKey series;
  final LibraryModel model;
  final List<LocalBook> members;
  final ValueChanged<LocalBook> onOpen;
  final ValueChanged<LocalBook> onManage;

  @override
  State<SeriesDetail> createState() => _SeriesDetailState();
}

class _SeriesDetailState extends State<SeriesDetail> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final members = widget.members;
    final index = model.index;
    final visible = model.visible.map((book) => book.id).toSet();
    final counts = <_Section, int>{};
    final sections = <_Section, List<LocalBook>>{};
    final covers = <String>[];
    var matches = 0;
    // Members are already in volume order. Filter only the rows and resume
    // target; the cover and inventory describe the entire series.
    for (final book in members) {
      final type = _Section.of(index.books[book.id]!.position);
      counts[type] = (counts[type] ?? 0) + 1;
      final cover = book.coverPath;
      if (cover != null && cover.isNotEmpty) covers.add(cover);
      final match = visible.contains(book.id);
      if (match) matches++;
      if (_showAll || match) {
        (sections[type] ??= []).add(book);
      }
    }
    final resume = mostRecentUnfinished(
      sections.values.expand((books) => books),
    );
    final filtered = matches < members.length;
    final colors = Theme.of(context).colorScheme;
    String t(String en, String zh) => libraryText(context, en, zh);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: CustomScrollView(
          slivers: [
            if (model.busy)
              const SliverToBoxAdapter(child: LinearProgressIndicator()),
            SliverToBoxAdapter(
              child: _SeriesHeader(
                series: widget.series,
                counts: counts,
                total: members.length,
                cover: _SeriesCover(model: model, paths: covers),
                resume: resume == null
                    ? null
                    : FilledButton.icon(
                        onPressed: model.busy
                            ? null
                            : () => widget.onOpen(resume),
                        icon: const Icon(Icons.menu_book_outlined, size: 19),
                        label: Text(
                          "${t('Continue reading', '繼續閱讀')} · ${_label(context, resume)}",
                        ),
                      ),
              ),
            ),
            if (filtered)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text(
                        t(
                          '$matches of ${members.length} match',
                          '符合 $matches／共 ${members.length} 本',
                        ),
                      ),
                      TextButton.icon(
                        icon: Icon(
                          _showAll
                              ? Icons.filter_alt_outlined
                              : Icons.library_books_outlined,
                        ),
                        onPressed: model.busy
                            ? null
                            : () => setState(() => _showAll = !_showAll),
                        label: Text(
                          _showAll
                              ? t('Show matches', '只看符合項目')
                              : t('View entire series', '查看全系列'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (sections.isEmpty && !model.busy)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(t('No matching books', '沒有符合條件的書籍')),
                  ),
                ),
              ),
            for (final section in sections.entries) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
                  child: Semantics(
                    header: true,
                    child: Text(
                      section.key.heading(context),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                        letterSpacing: .8,
                      ),
                    ),
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: section.value.length,
                itemBuilder: (context, i) {
                  final book = section.value[i];
                  return _VolumeRow(
                    key: ValueKey(book.id),
                    book: book,
                    label: _label(context, book),
                    duplicate: index.duplicates.contains(book.id),
                    onTap: model.busy ? null : () => widget.onOpen(book),
                    onManage: model.busy ? null : () => widget.onManage(book),
                  );
                },
              ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  String _label(BuildContext context, LocalBook book) {
    final position = widget.model.index.books[book.id]!.position;
    if (position == unnumbered) return book.title;
    if (position.isExtra) return position.label!;
    return positionText(context, position);
  }
}

class _SeriesHeader extends StatelessWidget {
  const _SeriesHeader({
    required this.series,
    required this.counts,
    required this.total,
    required this.cover,
    required this.resume,
  });
  final SeriesKey series;
  final Map<_Section, int> counts;
  final int total;
  final Widget cover;
  final Widget? resume;

  @override
  Widget build(BuildContext context) {
    String t(String en, String zh) => libraryText(context, en, zh);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final inventory = [
      t(total == 1 ? '1 book' : '$total books', '已收錄 $total 本'),
      for (final entry in counts.entries)
        '${entry.key.heading(context)} ${entry.value}',
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              colors.primaryContainer.withValues(alpha: .50),
              colors.surface,
            ),
            colors.surfaceContainerLow,
          ],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow =
              constraints.maxWidth < 480 ||
              MediaQuery.textScalerOf(context).scale(14) > 19;
          final width = (constraints.maxWidth * .24).clamp(76.0, 126.0);
          return Padding(
            padding: EdgeInsets.symmetric(
              horizontal: narrow ? 16 : 24,
              vertical: 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: width,
                      height: width / 0.7,
                      child: ExcludeSemantics(child: cover),
                    ),
                    SizedBox(width: narrow ? 16 : 24),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              series.name,
                              style:
                                  (narrow
                                          ? theme.textTheme.titleLarge
                                          : theme.textTheme.headlineSmall)
                                      ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        height: 1.28,
                                      ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            series.author.isEmpty
                                ? t('Unknown author', '未知作者')
                                : series.author,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            inventory.join(' · '),
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: colors.primary,
                            ),
                          ),
                          if (!narrow && resume != null) ...[
                            const SizedBox(height: 12),
                            resume!,
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (narrow && resume != null) ...[
                  const SizedBox(height: 14),
                  resume!,
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SeriesCover extends StatelessWidget {
  const _SeriesCover({required this.model, required this.paths});
  final LibraryModel model;
  final List<String> paths;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget image(int start) {
      for (var i = start; i < paths.length; i++) {
        try {
          return Image.file(
            model.repository.file(paths[i]),
            cacheWidth: 384,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => image(i + 1),
          );
        } on FormatException {
          // Invalid stored paths must not escape the managed library.
          continue;
        }
      }
      return Icon(
        Icons.menu_book_outlined,
        size: 40,
        color: colors.onSurfaceVariant,
      );
    }

    return Material(
      elevation: 3,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(7),
      color: colors.surfaceContainerHighest,
      child: image(0),
    );
  }
}

class _VolumeRow extends StatelessWidget {
  const _VolumeRow({
    super.key,
    required this.book,
    required this.label,
    required this.duplicate,
    required this.onTap,
    required this.onManage,
  });
  final LocalBook book;
  final String label;
  final bool duplicate;
  final VoidCallback? onTap;
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    String t(String en, String zh) => libraryText(context, en, zh);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reading = book.completedAt == null && book.lastReadAt != null;
    final progress = book.progress.clamp(0.0, 1.0);
    final status = Text(
      book.completedAt != null
          ? t('Completed', '已讀完')
          : reading
          ? '${(progress * 100).round()}%'
          : t('Not started', '未開始'),
      style: theme.textTheme.bodySmall?.copyWith(
        color: reading ? colors.primary : colors.onSurfaceVariant,
      ),
    );
    final title = Text(
      label,
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    );
    final stack =
        MediaQuery.textScalerOf(context).scale(14) > 19 ||
        (MediaQuery.sizeOf(context).width < 480 && label.length > 10);
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          onLongPress: onManage,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 5, 8, 5),
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (stack) ...[
                          title,
                          const SizedBox(height: 3),
                          status,
                        ] else
                          Row(
                            children: [
                              Expanded(child: title),
                              const SizedBox(width: 12),
                              status,
                            ],
                          ),
                        if (duplicate) ...[
                          Text(
                            t('Duplicate', '卷次重複'),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.error,
                            ),
                          ),
                          Text(book.title, style: theme.textTheme.bodySmall),
                        ],
                        if (reading) ...[
                          const SizedBox(height: 7),
                          LinearProgressIndicator(
                            value: progress,
                            minHeight: 3,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: t('Manage book', '管理書籍'),
                  icon: const Icon(Icons.more_horiz),
                  onPressed: onManage,
                ),
              ],
            ),
          ),
        ),
        Divider(
          height: 1,
          indent: 20,
          endIndent: 20,
          color: colors.outlineVariant,
        ),
      ],
    );
  }
}
