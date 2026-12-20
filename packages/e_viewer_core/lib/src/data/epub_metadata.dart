import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

class EpubMetadata {
  const EpubMetadata({
    required this.title,
    required this.author,
    required this.series,
    required this.hash,
    required this.size,
    this.position,
    this.collectionWarning,
    this.titleFromFile = false,
    this.cover,
    this.coverExtension,
  });
  final String title;
  final String author;
  final String series;
  final String? position;
  final String? collectionWarning;
  final bool titleFromFile;
  final String hash;
  final int size;
  final Uint8List? cover;
  final String? coverExtension;
}

/// Preview does not retain a batch worth of full-resolution covers.
EpubMetadata inspectEpub(String path) => readEpub(path, includeCover: false);

/// Called in a background isolate. Archive names are never extracted to disk.
EpubMetadata readEpub(String path, {bool includeCover = true}) {
  final input = InputFileStream(path);
  try {
    final archive = ZipDecoder().decodeStream(input);
    List<int> read(String name, int limit) {
      final entry = archive.findFile(name);
      if (entry == null || !entry.isFile || entry.size > limit) {
        throw const FormatException('Missing or oversized EPUB resource');
      }
      final bytes = entry.content;
      if (bytes.length > limit) {
        throw const FormatException('Oversized EPUB resource');
      }
      return bytes;
    }

    XmlDocument xml(String name) =>
        XmlDocument.parse(utf8.decode(read(name, 2 * 1024 * 1024)));
    final container = xml('META-INF/container.xml');
    final root = container.descendants
        .whereType<XmlElement>()
        .where((e) => e.name.local == 'rootfile')
        .firstOrNull;
    final packagePath = root?.getAttribute('full-path');
    if (packagePath == null) {
      throw const FormatException('Invalid EPUB container');
    }
    final opf = xml(packagePath);
    final package = opf.rootElement;
    if (package.name.local != 'package') {
      throw const FormatException('Invalid EPUB package');
    }
    final elements = package.descendants.whereType<XmlElement>().toList();
    final items = elements.where((e) => e.name.local == 'item').toList();
    final spine = elements.where((e) => e.name.local == 'itemref').toList();
    if (spine.isEmpty ||
        !spine.any(
          (ref) => items.any(
            (item) =>
                item.getAttribute('id') == ref.getAttribute('idref') &&
                archive.findFile(
                      _resource(packagePath, item.getAttribute('href') ?? ''),
                    ) !=
                    null,
          ),
        )) {
      throw const FormatException('EPUB has no readable chapters');
    }
    String value(String name) => elements
        .where((e) => e.name.local == name)
        .map((e) => e.innerText.trim())
        .where((s) => s.isNotEmpty)
        .join(', ');
    final meta = elements.where((e) => e.name.local == 'meta');
    final coverId = meta
        .where((e) => e.getAttribute('name') == 'cover')
        .firstOrNull
        ?.getAttribute('content');
    final coverItem =
        items
            .where(
              (e) => (e.getAttribute('properties') ?? '')
                  .split(' ')
                  .contains('cover-image'),
            )
            .firstOrNull ??
        items
            .where((e) => coverId != null && e.getAttribute('id') == coverId)
            .firstOrNull;
    Uint8List? cover;
    String? extension;
    if (includeCover && coverItem != null) {
      final media = coverItem.getAttribute('media-type');
      extension = switch (media) {
        'image/jpeg' => '.jpg',
        'image/png' => '.png',
        'image/webp' => '.webp',
        _ => null,
      };
      if (extension != null) {
        try {
          cover = Uint8List.fromList(
            read(
              _resource(packagePath, coverItem.getAttribute('href') ?? ''),
              12 * 1024 * 1024,
            ),
          );
        } on FormatException {
          extension = null;
        }
      }
    }
    final title = value('title');
    final collection = _collection(meta);
    return EpubMetadata(
      title: title.isEmpty ? p.basenameWithoutExtension(path) : title,
      author: value('creator'),
      series: collection.name,
      position: collection.position,
      collectionWarning: collection.warning,
      titleFromFile: title.isEmpty,
      hash: contentHash(path),
      size: File(path).lengthSync(),
      cover: cover,
      coverExtension: extension,
    );
  } finally {
    input.closeSync();
  }
}

/// A position is only meaningful for the collection it refines. Keep
/// ambiguous or malformed values for review instead of guessing a volume.
({String name, String? position, String? warning}) _collection(
  Iterable<XmlElement> meta,
) {
  final names = <String, Set<String>>{};
  final relations = <String, Map<String, List<String>>>{};
  final collections = <XmlElement>[];
  final hints = <String>[];
  final calibre = <String>{}, indexes = <String>{};
  for (final e in meta) {
    final name = e.getAttribute('name');
    final value = e.getAttribute('content')?.trim() ?? '';
    if (name == 'calibre:series' && value.isNotEmpty) calibre.add(value);
    if (name == 'calibre:series_index' && value.isNotEmpty) indexes.add(value);
    final property = e.getAttribute('property');
    if (property == 'belongs-to-collection' && e.innerText.trim().isNotEmpty) {
      collections.add(e);
    }
    if (property == 'collection-type' || property == 'group-position') {
      final ref = e.getAttribute('refines') ?? '';
      final fields = relations.putIfAbsent(ref, () => {});
      (fields[property!] ??= []).add(e.innerText.trim());
    }
  }
  for (final name in calibre) {
    names[name] = calibre.length == 1 ? {...indexes} : {};
  }
  if (calibre.length != 1 && indexes.isNotEmpty) hints.addAll(indexes);
  final typed = collections
      .where(
        (e) =>
            relations['#${e.getAttribute('id')}']?['collection-type']?.contains(
              'series',
            ) ==
            true,
      )
      .toList();
  final ids = <String>{};
  for (final entry in collections) {
    final id = entry.getAttribute('id');
    final ref = id == null || id.isEmpty ? null : '#$id';
    if (ref != null && !ids.add(ref)) hints.add(entry.innerText.trim());
    if (typed.isNotEmpty && !typed.contains(entry)) continue;
    final name = entry.innerText.trim();
    final positions = ref == null ? null : relations[ref]?['group-position'];
    (names[name] ??= {}).addAll(positions ?? const []);
  }
  for (final e in relations.entries) {
    if (!ids.contains(e.key)) {
      hints.addAll(e.value['group-position'] ?? const []);
    }
  }
  if (names.length > 1) {
    hints.addAll(names.entries.map((e) => [e.key, ...e.value].join(' · ')));
  }
  final only = names.length == 1 ? names.entries.single : null;
  final positions = only?.value ?? <String>{};
  if (positions.length > 1) hints.addAll(positions);
  final position = positions.length == 1 && hints.isEmpty
      ? positions.single
      : null;
  return (
    name: only?.key ?? '',
    position: position,
    warning: hints.isEmpty ? null : hints.join(' / '),
  );
}

String _resource(String opf, String href) => p.posix.normalize(
  p.posix.join(
    p.posix.dirname(opf),
    Uri.decodeComponent(href.split('#').first),
  ),
);

String contentHash(String path) {
  final output = _DigestSink();
  final sink = sha256.startChunkedConversion(output);
  final file = File(path).openSync();
  try {
    while (true) {
      final bytes = file.readSync(64 * 1024);
      if (bytes.isEmpty) break;
      sink.add(bytes);
    }
    sink.close();
    return output.digest.toString();
  } finally {
    file.closeSync();
  }
}

class _DigestSink implements Sink<Digest> {
  late Digest digest;
  @override
  void add(Digest data) => digest = data;
  @override
  void close() {}
}
