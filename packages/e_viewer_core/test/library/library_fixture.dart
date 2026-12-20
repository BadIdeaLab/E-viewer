import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';

Future<File> epubFixture(
  Directory root, {
  String name = 'sample.epub',
  String title = 'A Book',
  String series = 'Series One',
  String author = 'Writer',
  String metadata = '',
  bool hasTitle = true,
  bool validSpine = true,
  bool cover = true,
}) async {
  final archive = Archive();
  void add(String path, List<int> bytes) =>
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
  add('mimetype', utf8.encode('application/epub+zip'));
  add(
    'META-INF/container.xml',
    utf8.encode(
      '<container><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
    ),
  );
  add(
    'OPS/book.opf',
    utf8.encode('''
  <package xmlns:dc="http://purl.org/dc/elements/1.1/">
    <metadata>${hasTitle ? '<dc:title>$title</dc:title>' : ''}<dc:creator>$author</dc:creator>
      ${series.isEmpty ? '' : '<meta name="calibre:series" content="$series"/>'}$metadata</metadata>
    <manifest><item id="chapter" href="chapter.xhtml" media-type="application/xhtml+xml"/>
      ${cover ? '<item id="cover" href="images/cover.png" media-type="image/png" properties="cover-image"/>' : ''}</manifest>
    <spine><itemref idref="${validSpine ? 'chapter' : 'missing'}"/></spine>
  </package>'''),
  );
  add(
    'OPS/chapter.xhtml',
    utf8.encode(
      '<html xmlns="http://www.w3.org/1999/xhtml"><body><p>Chapter text</p></body></html>',
    ),
  );
  if (cover) {
    add(
      'OPS/images/cover.png',
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aP2kAAAAASUVORK5CYII=',
      ),
    );
  }
  return File('${root.path}/$name').writeAsBytes(ZipEncoder().encode(archive));
}
