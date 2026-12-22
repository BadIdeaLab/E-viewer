import 'package:flutter/material.dart';
import '../library_text.dart';
import '../series/import_plan.dart';
import '../series/series_index.dart';

String seriesSourceText(BuildContext context, SeriesSource source) {
  String t(String en, String zh) => libraryText(context, en, zh);
  return switch (source) {
    SeriesSource.filename => t('From filename', '依檔名辨識'),
    SeriesSource.manual => t('Manual', '手動指定'),
    SeriesSource.excluded => t('Keep standalone', '保持單行本'),
    SeriesSource.metadata => t('Book metadata', '書目資料'),
    SeriesSource.title => t('From title', '依書名辨識'),
    SeriesSource.unknown => t('Not identified', '未辨識出系列'),
  };
}

class SeriesTargetLabel extends StatelessWidget {
  const SeriesTargetLabel(this.series, {super.key, this.count});
  final SeriesKey? series;
  final int? count;

  @override
  Widget build(BuildContext context) {
    String t(String en, String zh) => libraryText(context, en, zh);
    final target = series;
    if (target == null) return Text(t('Standalone', '單行本'));
    final author = target.author.isEmpty
        ? t('Unknown author', '未知作者')
        : target.author;
    final byline = t('Series author: $author', '系列作者：$author');
    final inventory = count == null ? '' : t(' · $count books', ' · $count 本');
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          target.name,
          style: theme.textTheme.titleSmall,
          semanticsLabel: t('Series: ${target.name}', '系列：${target.name}'),
        ),
        const SizedBox(height: 2),
        Text(
          '$byline$inventory',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class SeriesTargetButton extends StatelessWidget {
  const SeriesTargetButton(
    this.series, {
    super.key,
    required this.onPressed,
    this.focusNode,
  });
  final FocusNode? focusNode;
  final SeriesKey? series;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    focusNode: focusNode,
    style: OutlinedButton.styleFrom(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    ),
    child: Row(
      children: [
        Expanded(child: SeriesTargetLabel(series)),
        const SizedBox(width: 8),
        const Icon(Icons.expand_more),
      ],
    ),
  );
}

Future<SeriesChoice?> pickSeries(
  BuildContext context, {
  required Map<SeriesKey, int> existing,
  required String author,
  required SeriesKey? detected,
  SeriesKey? origin,
  List<String> authors = const [],
}) {
  return showModalBottomSheet<SeriesChoice>(
    context: context,
    useRootNavigator: false,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _SeriesSheet(existing, author, detected, origin, authors),
  );
}

class _SeriesSheet extends StatefulWidget {
  const _SeriesSheet(
    this.existing,
    this.author,
    this.detected,
    this.origin,
    this.authors,
  );
  final List<String> authors;
  final Map<SeriesKey, int> existing;
  final String author;
  final SeriesKey? detected;
  final SeriesKey? origin;
  @override
  State<_SeriesSheet> createState() => _SeriesSheetState();
}

class _SeriesSheetState extends State<_SeriesSheet> {
  bool _creating = false;
  late String _name = widget.detected?.name ?? '';
  late String _author = widget.author;
  String _search = '';
  bool _verified = false;
  String t(String en, String zh) => libraryText(context, en, zh);
  void _finish(SeriesChoice value) => Navigator.pop(context, value);

  @override
  Widget build(BuildContext context) {
    final target = SeriesKey(_name, _author);
    final sameName = widget.existing.keys.where(
      (k) => normalizeSeries(k.name) == normalizeSeries(_name),
    );
    final matches =
        widget.existing.keys
            .where(
              (k) => normalizeSeries(
                '${k.name} ${k.author}',
              ).contains(normalizeSeries(_search)),
            )
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(
              t('Target series', '目標系列'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (!_creating) ...[
              if (widget.origin != null)
                ListTile(
                  leading: const Icon(Icons.push_pin_outlined),
                  title: Text(t('Use current series', '沿用目前系列')),
                  subtitle: SeriesTargetLabel(widget.origin),
                  onTap: () => _finish(SeriesChoice.manual(widget.origin!)),
                ),
              ListTile(
                leading: const Icon(Icons.auto_awesome_outlined),
                title: Text(t('Automatic', '自動辨識')),
                subtitle: SeriesTargetLabel(widget.detected),
                onTap: () => _finish(const SeriesChoice.auto()),
              ),
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(t('Create series', '建立新系列')),
                onTap: () => setState(() => _creating = true),
              ),
              ListTile(
                leading: const Icon(Icons.book_outlined),
                title: Text(t('Keep standalone', '不加入系列（單行本）')),
                onTap: () => _finish(const SeriesChoice.standalone()),
              ),
              const Divider(),
              Text(
                t('Choose existing series', '選擇已有系列'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (widget.existing.isEmpty) Text(t('No series yet', '尚無系列')),
              if (widget.existing.length > 5)
                TextField(
                  key: const ValueKey('search-series'),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: t('Series or author', '系列或作者'),
                  ),
                  onChanged: (s) => setState(() => _search = s),
                ),
              for (final key in matches) _existingTile(key),
            ] else ...[
              if (widget.authors.length > 1)
                DropdownButton<String>(
                  isExpanded: true,
                  value: _author,
                  items: [
                    for (final author in widget.authors)
                      DropdownMenuItem(
                        value: author,
                        child: Text(
                          author.isEmpty ? t('Unknown author', '未知作者') : author,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() {
                    _author = v!;
                    _verified = false;
                  }),
                ),
              TextFormField(
                initialValue: _name,
                key: const ValueKey('new-series'),
                autofocus: true,
                decoration: InputDecoration(
                  labelText: t('New series name', '新系列名稱'),
                ),
                onChanged: (s) => setState(() {
                  _name = s;
                  _verified = false;
                }),
              ),
              if (sameName.isNotEmpty) ...[
                Text(
                  t(
                    'Check existing series with this name first.',
                    '已有同名系列，請先核對作者和冊數。',
                  ),
                ),
                for (final key in sameName) _existingTile(key),
                if (!widget.existing.containsKey(target))
                  CheckboxListTile(
                    value: _verified,
                    title: Text(
                      t('Different author, create separately', '作者不同，分開建立'),
                    ),
                    onChanged: (v) => setState(() => _verified = v == true),
                  ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed:
                    _name.trim().isEmpty || (sameName.isNotEmpty && !_verified)
                    ? null
                    : () => _finish(SeriesChoice.manual(target)),
                child: Text(t('Use this name', '使用此名稱')),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _creating = false;
                  _name = widget.detected?.name ?? '';
                  _search = '';
                  _verified = false;
                }),
                child: Text(t('Back', '返回')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _existingTile(SeriesKey key) {
    final count = widget.existing[key]!;
    return ListTile(
      title: SeriesTargetLabel(key, count: count),
      onTap: () => _finish(SeriesChoice.manual(key)),
    );
  }
}
