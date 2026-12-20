import 'dart:io';
import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/library_database.dart';
import '../library_model.dart';
import '../library_text.dart';
import '../series/import_plan.dart';
import '../series/series_index.dart';
import 'series_picker.dart';
import 'volume_editor.dart';

class BookEditor extends StatefulWidget {
  const BookEditor({super.key, required this.book, required this.model});
  final LocalBook book;
  final LibraryModel model;
  @override
  State<BookEditor> createState() => _BookEditorState();
}

class _BookEditorState extends State<BookEditor> {
  late final _title = TextEditingController(text: widget.book.title);
  late final _author = TextEditingController(text: widget.book.author);
  late Volume? _position = overridePosition(
    widget.model.overrides[widget.book.id],
  );
  late SeriesChoice _choice = _originalChoice();

  SeriesChoice _originalChoice() {
    final edit = widget.model.overrides[widget.book.id];
    if (edit == null) return const SeriesChoice.auto();
    if (edit.name.isEmpty) return const SeriesChoice.standalone();
    return SeriesChoice.manual(SeriesKey(edit.name, edit.author));
  }

  SeriesIndex _indexFor(SeriesKey? target) {
    final book = widget.book;
    final model = widget.model;
    if (target == null &&
        model.overrides[book.id] == null &&
        book.title == _title.text &&
        book.author == _author.text) {
      return model.index;
    }
    final rows = model.books.map(
      (b) => b.id == book.id
          ? describeBook(b.copyWith(title: _title.text, author: _author.text))
          : describeBook(b),
    );
    final edits = {...model.overrides}..remove(book.id);
    if (target != null) edits[book.id] = target.assign(book.id);
    return SeriesIndex.build(rows, edits);
  }

  SeriesInfo get _automatic => _indexFor(null).books[widget.book.id]!;

  Future<void> _choose() async {
    final result = await pickSeries(
      context,
      existing: {
        for (final e in widget.model.index.members.entries)
          e.key: e.value.length,
      },
      author: _author.text,
      detected: _automatic.key,
    );
    if (result == null || !mounted) return;
    setState(() {
      _choice = result;
      if (result.target == null) _position = null;
    });
  }

  Widget _seriesControls() {
    final index = _indexFor(_choice.target);
    final auto = index.books[widget.book.id]!;
    final suggestion = index.suggestions[widget.book.id]?.hint.value.label;
    final target = _choice.automatic ? auto.key : _choice.target;
    final source = _choice.automatic
        ? auto.source
        : _choice.standalone
        ? SeriesSource.excluded
        : SeriesSource.manual;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text('${t("Series", "系列")} · ${seriesSourceText(context, source)}'),
        SeriesTargetButton(target, onPressed: _saving ? null : _choose),
        if (target != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(positionText(context, _position ?? auto.position)),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _saving
                ? null
                : () async {
                    final result = await editPosition(
                      context,
                      _position ?? auto.position,
                      suggestion: suggestion,
                    );
                    if (mounted && result != null) {
                      setState(() => _position = result.value);
                    }
                  },
          ),
        if (!_choice.automatic || _position != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _saving
                  ? null
                  : () => setState(() {
                      _choice = const SeriesChoice.auto();
                      _position = null;
                    }),
              child: Text(t('Restore automatic detection', '恢復自動辨識')),
            ),
          ),
      ],
    );
  }

  late final Set<int> _collections = widget.model
      .categories(widget.book.id)
      .map((c) => c.id)
      .toSet();
  File? _cover;
  bool _saving = false;
  String? _error;
  String t(String en, String zh) => libraryText(context, en, zh);
  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    if (_cover != null && (Platform.isIOS || Platform.isAndroid)) {
      unawaited(
        FilePicker.clearTemporaryFiles().then<void>(
          (_) {},
          onError: (Object _) {},
        ),
      );
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_title.text.trim().isEmpty) {
        throw FormatException(t('Title is required', '請填寫書名'));
      }
      final target = _choice.automatic ? _automatic.key : _choice.target;
      final correction = _choice.standalone
          ? excludeBook(widget.book.id)
          : (_choice.automatic && _position == null)
          ? null
          : target?.assign(widget.book.id, position: _position);
      await widget.model.repository.edit(
        widget.book,
        title: _title.text,
        author: _author.text,
        correction: correction,
        collections: _collections,
        cover: _cover,
      );
      if (Platform.isIOS || Platform.isAndroid) {
        await FilePicker.clearTemporaryFiles();
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '$error';
        });
      }
    }
  }

  Future<void> _pickCover() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
      );
      final path = result?.files.single.path;
      if (path != null && mounted) setState(() => _cover = File(path));
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(
        title: Text(t('Edit book', '編輯書籍')),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(t('Save', '儲存')),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_saving) const LinearProgressIndicator(),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          TextField(
            controller: _title,
            onChanged: (_) => setState(() {}),
            enabled: !_saving,
            decoration: InputDecoration(labelText: t('Title', '書名')),
          ),
          TextField(
            controller: _author,
            onChanged: (_) => setState(() {}),
            enabled: !_saving,
            decoration: InputDecoration(labelText: t('Author', '作者')),
          ),
          _seriesControls(),
          const SizedBox(height: 16),
          if (_cover != null)
            SizedBox(
              height: 160,
              child: Image.file(
                _cover!,
                errorBuilder: (_, _, _) => Text(t('Invalid image', '無法讀取圖片')),
              ),
            ),
          OutlinedButton.icon(
            onPressed: _saving ? null : _pickCover,
            icon: const Icon(Icons.image_outlined),
            label: Text(t('Choose cover', '更換封面')),
          ),
          const SizedBox(height: 16),
          Text(
            t('Collections (choose multiple)', '分類（可多選）'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final c in widget.model.collections)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(c.name),
              value: _collections.contains(c.id),
              onChanged: _saving
                  ? null
                  : (selected) => setState(() {
                      if (selected == true) {
                        _collections.add(c.id);
                      } else {
                        _collections.remove(c.id);
                      }
                    }),
            ),
          if (widget.model.collections.isEmpty)
            Text(
              t('Create collections from the shelf toolbar.', '請先由書架上方建立分類。'),
            ),
        ],
      ),
    ),
  );
}

class CollectionManager extends StatefulWidget {
  const CollectionManager({super.key});
  @override
  State<CollectionManager> createState() => _CollectionManagerState();
}

class _CollectionManagerState extends State<CollectionManager> {
  final _name = TextEditingController();
  String? _error;
  bool _busy = false;
  String t(String en, String zh) => libraryText(context, en, zh);
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() fn) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await fn();
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rename(LibraryCollection collection) async {
    final controller = TextEditingController(text: collection.name);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('Rename collection', '重新命名分類')),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t('Cancel', '取消')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(t('Save', '儲存')),
          ),
        ],
      ),
    );
    // Dialog routes animate out after their Future completes.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    controller.dispose();
    if (value != null && mounted) {
      await context.read<LibraryModel>().repository.renameCollection(
        collection.id,
        value,
      );
    }
  }

  Future<void> _delete(LibraryCollection collection) async {
    final repo = context.read<LibraryModel>().repository;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('Delete collection?', '刪除分類？')),
        content: Text(
          t('Books in this collection will be kept.', '只移除分類，書籍仍會保留。'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t('Cancel', '取消')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t('Delete', '刪除')),
          ),
        ],
      ),
    );
    if (confirmed == true) await repo.deleteCollection(collection.id);
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<LibraryModel>();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .55,
          child: Column(
            children: [
              Text(
                t('Collections', '管理分類'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (_error != null) Text(_error!),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _name,
                      decoration: InputDecoration(
                        labelText: t('New collection', '新增分類'),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: t('Add collection', '新增分類'),
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                            await model.repository.addCollection(_name.text);
                            _name.clear();
                          }),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final c in model.collections)
                      ListTile(
                        title: Text(c.name),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: t('Rename', '重新命名'),
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: _busy
                                  ? null
                                  : () => _run(() => _rename(c)),
                            ),
                            IconButton(
                              tooltip: t('Delete', '刪除'),
                              icon: const Icon(Icons.delete_outline),
                              onPressed: _busy
                                  ? null
                                  : () => _run(() => _delete(c)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
