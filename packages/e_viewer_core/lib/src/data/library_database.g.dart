// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_database.dart';

// ignore_for_file: type=lint
class $LocalBooksTable extends LocalBooks
    with TableInfo<$LocalBooksTable, LocalBook> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalBooksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authorMeta = const VerificationMeta('author');
  @override
  late final GeneratedColumn<String> author = GeneratedColumn<String>(
    'author',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _seriesMeta = const VerificationMeta('series');
  @override
  late final GeneratedColumn<String> series = GeneratedColumn<String>(
    'series',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _titleFromFileMeta = const VerificationMeta(
    'titleFromFile',
  );
  @override
  late final GeneratedColumn<bool> titleFromFile = GeneratedColumn<bool>(
    'title_from_file',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("title_from_file" IN (0, 1))',
    ),
  );
  static const VerificationMeta _seriesPositionMeta = const VerificationMeta(
    'seriesPosition',
  );
  @override
  late final GeneratedColumn<String> seriesPosition = GeneratedColumn<String>(
    'series_position',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _filenameSeriesMeta = const VerificationMeta(
    'filenameSeries',
  );
  @override
  late final GeneratedColumn<String> filenameSeries = GeneratedColumn<String>(
    'filename_series',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _filenameKindMeta = const VerificationMeta(
    'filenameKind',
  );
  @override
  late final GeneratedColumn<String> filenameKind = GeneratedColumn<String>(
    'filename_kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _filenameLabelMeta = const VerificationMeta(
    'filenameLabel',
  );
  @override
  late final GeneratedColumn<String> filenameLabel = GeneratedColumn<String>(
    'filename_label',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _coverPathMeta = const VerificationMeta(
    'coverPath',
  );
  @override
  late final GeneratedColumn<String> coverPath = GeneratedColumn<String>(
    'cover_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentHashMeta = const VerificationMeta(
    'contentHash',
  );
  @override
  late final GeneratedColumn<String> contentHash = GeneratedColumn<String>(
    'content_hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _byteSizeMeta = const VerificationMeta(
    'byteSize',
  );
  @override
  late final GeneratedColumn<int> byteSize = GeneratedColumn<int>(
    'byte_size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _importedAtMeta = const VerificationMeta(
    'importedAt',
  );
  @override
  late final GeneratedColumn<DateTime> importedAt = GeneratedColumn<DateTime>(
    'imported_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastReadAtMeta = const VerificationMeta(
    'lastReadAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastReadAt = GeneratedColumn<DateTime>(
    'last_read_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _progressMeta = const VerificationMeta(
    'progress',
  );
  @override
  late final GeneratedColumn<double> progress = GeneratedColumn<double>(
    'progress',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastLocationMeta = const VerificationMeta(
    'lastLocation',
  );
  @override
  late final GeneratedColumn<String> lastLocation = GeneratedColumn<String>(
    'last_location',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    author,
    series,
    titleFromFile,
    seriesPosition,
    filenameSeries,
    filenameKind,
    filenameLabel,
    filePath,
    coverPath,
    contentHash,
    byteSize,
    importedAt,
    lastReadAt,
    progress,
    lastLocation,
    completedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_books';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalBook> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('author')) {
      context.handle(
        _authorMeta,
        author.isAcceptableOrUnknown(data['author']!, _authorMeta),
      );
    }
    if (data.containsKey('series')) {
      context.handle(
        _seriesMeta,
        series.isAcceptableOrUnknown(data['series']!, _seriesMeta),
      );
    }
    if (data.containsKey('title_from_file')) {
      context.handle(
        _titleFromFileMeta,
        titleFromFile.isAcceptableOrUnknown(
          data['title_from_file']!,
          _titleFromFileMeta,
        ),
      );
    }
    if (data.containsKey('series_position')) {
      context.handle(
        _seriesPositionMeta,
        seriesPosition.isAcceptableOrUnknown(
          data['series_position']!,
          _seriesPositionMeta,
        ),
      );
    }
    if (data.containsKey('filename_series')) {
      context.handle(
        _filenameSeriesMeta,
        filenameSeries.isAcceptableOrUnknown(
          data['filename_series']!,
          _filenameSeriesMeta,
        ),
      );
    }
    if (data.containsKey('filename_kind')) {
      context.handle(
        _filenameKindMeta,
        filenameKind.isAcceptableOrUnknown(
          data['filename_kind']!,
          _filenameKindMeta,
        ),
      );
    }
    if (data.containsKey('filename_label')) {
      context.handle(
        _filenameLabelMeta,
        filenameLabel.isAcceptableOrUnknown(
          data['filename_label']!,
          _filenameLabelMeta,
        ),
      );
    }
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    } else if (isInserting) {
      context.missing(_filePathMeta);
    }
    if (data.containsKey('cover_path')) {
      context.handle(
        _coverPathMeta,
        coverPath.isAcceptableOrUnknown(data['cover_path']!, _coverPathMeta),
      );
    }
    if (data.containsKey('content_hash')) {
      context.handle(
        _contentHashMeta,
        contentHash.isAcceptableOrUnknown(
          data['content_hash']!,
          _contentHashMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contentHashMeta);
    }
    if (data.containsKey('byte_size')) {
      context.handle(
        _byteSizeMeta,
        byteSize.isAcceptableOrUnknown(data['byte_size']!, _byteSizeMeta),
      );
    } else if (isInserting) {
      context.missing(_byteSizeMeta);
    }
    if (data.containsKey('imported_at')) {
      context.handle(
        _importedAtMeta,
        importedAt.isAcceptableOrUnknown(data['imported_at']!, _importedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_importedAtMeta);
    }
    if (data.containsKey('last_read_at')) {
      context.handle(
        _lastReadAtMeta,
        lastReadAt.isAcceptableOrUnknown(
          data['last_read_at']!,
          _lastReadAtMeta,
        ),
      );
    }
    if (data.containsKey('progress')) {
      context.handle(
        _progressMeta,
        progress.isAcceptableOrUnknown(data['progress']!, _progressMeta),
      );
    }
    if (data.containsKey('last_location')) {
      context.handle(
        _lastLocationMeta,
        lastLocation.isAcceptableOrUnknown(
          data['last_location']!,
          _lastLocationMeta,
        ),
      );
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalBook map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalBook(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      author: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}author'],
      )!,
      series: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}series'],
      )!,
      titleFromFile: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}title_from_file'],
      ),
      seriesPosition: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}series_position'],
      ),
      filenameSeries: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}filename_series'],
      ),
      filenameKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}filename_kind'],
      ),
      filenameLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}filename_label'],
      ),
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      )!,
      coverPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_path'],
      ),
      contentHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_hash'],
      )!,
      byteSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}byte_size'],
      )!,
      importedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}imported_at'],
      )!,
      lastReadAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_read_at'],
      ),
      progress: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}progress'],
      )!,
      lastLocation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_location'],
      ),
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      ),
    );
  }

  @override
  $LocalBooksTable createAlias(String alias) {
    return $LocalBooksTable(attachedDatabase, alias);
  }
}

class LocalBook extends DataClass implements Insertable<LocalBook> {
  final String id;
  final String title;
  final String author;
  final String series;
  final bool? titleFromFile;
  final String? seriesPosition;
  final String? filenameSeries;
  final String? filenameKind;
  final String? filenameLabel;
  final String filePath;
  final String? coverPath;
  final String contentHash;
  final int byteSize;
  final DateTime importedAt;
  final DateTime? lastReadAt;
  final double progress;
  final String? lastLocation;
  final DateTime? completedAt;
  const LocalBook({
    required this.id,
    required this.title,
    required this.author,
    required this.series,
    this.titleFromFile,
    this.seriesPosition,
    this.filenameSeries,
    this.filenameKind,
    this.filenameLabel,
    required this.filePath,
    this.coverPath,
    required this.contentHash,
    required this.byteSize,
    required this.importedAt,
    this.lastReadAt,
    required this.progress,
    this.lastLocation,
    this.completedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['author'] = Variable<String>(author);
    map['series'] = Variable<String>(series);
    if (!nullToAbsent || titleFromFile != null) {
      map['title_from_file'] = Variable<bool>(titleFromFile);
    }
    if (!nullToAbsent || seriesPosition != null) {
      map['series_position'] = Variable<String>(seriesPosition);
    }
    if (!nullToAbsent || filenameSeries != null) {
      map['filename_series'] = Variable<String>(filenameSeries);
    }
    if (!nullToAbsent || filenameKind != null) {
      map['filename_kind'] = Variable<String>(filenameKind);
    }
    if (!nullToAbsent || filenameLabel != null) {
      map['filename_label'] = Variable<String>(filenameLabel);
    }
    map['file_path'] = Variable<String>(filePath);
    if (!nullToAbsent || coverPath != null) {
      map['cover_path'] = Variable<String>(coverPath);
    }
    map['content_hash'] = Variable<String>(contentHash);
    map['byte_size'] = Variable<int>(byteSize);
    map['imported_at'] = Variable<DateTime>(importedAt);
    if (!nullToAbsent || lastReadAt != null) {
      map['last_read_at'] = Variable<DateTime>(lastReadAt);
    }
    map['progress'] = Variable<double>(progress);
    if (!nullToAbsent || lastLocation != null) {
      map['last_location'] = Variable<String>(lastLocation);
    }
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    return map;
  }

  LocalBooksCompanion toCompanion(bool nullToAbsent) {
    return LocalBooksCompanion(
      id: Value(id),
      title: Value(title),
      author: Value(author),
      series: Value(series),
      titleFromFile: titleFromFile == null && nullToAbsent
          ? const Value.absent()
          : Value(titleFromFile),
      seriesPosition: seriesPosition == null && nullToAbsent
          ? const Value.absent()
          : Value(seriesPosition),
      filenameSeries: filenameSeries == null && nullToAbsent
          ? const Value.absent()
          : Value(filenameSeries),
      filenameKind: filenameKind == null && nullToAbsent
          ? const Value.absent()
          : Value(filenameKind),
      filenameLabel: filenameLabel == null && nullToAbsent
          ? const Value.absent()
          : Value(filenameLabel),
      filePath: Value(filePath),
      coverPath: coverPath == null && nullToAbsent
          ? const Value.absent()
          : Value(coverPath),
      contentHash: Value(contentHash),
      byteSize: Value(byteSize),
      importedAt: Value(importedAt),
      lastReadAt: lastReadAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastReadAt),
      progress: Value(progress),
      lastLocation: lastLocation == null && nullToAbsent
          ? const Value.absent()
          : Value(lastLocation),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
    );
  }

  factory LocalBook.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalBook(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      author: serializer.fromJson<String>(json['author']),
      series: serializer.fromJson<String>(json['series']),
      titleFromFile: serializer.fromJson<bool?>(json['titleFromFile']),
      seriesPosition: serializer.fromJson<String?>(json['seriesPosition']),
      filenameSeries: serializer.fromJson<String?>(json['filenameSeries']),
      filenameKind: serializer.fromJson<String?>(json['filenameKind']),
      filenameLabel: serializer.fromJson<String?>(json['filenameLabel']),
      filePath: serializer.fromJson<String>(json['filePath']),
      coverPath: serializer.fromJson<String?>(json['coverPath']),
      contentHash: serializer.fromJson<String>(json['contentHash']),
      byteSize: serializer.fromJson<int>(json['byteSize']),
      importedAt: serializer.fromJson<DateTime>(json['importedAt']),
      lastReadAt: serializer.fromJson<DateTime?>(json['lastReadAt']),
      progress: serializer.fromJson<double>(json['progress']),
      lastLocation: serializer.fromJson<String?>(json['lastLocation']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'author': serializer.toJson<String>(author),
      'series': serializer.toJson<String>(series),
      'titleFromFile': serializer.toJson<bool?>(titleFromFile),
      'seriesPosition': serializer.toJson<String?>(seriesPosition),
      'filenameSeries': serializer.toJson<String?>(filenameSeries),
      'filenameKind': serializer.toJson<String?>(filenameKind),
      'filenameLabel': serializer.toJson<String?>(filenameLabel),
      'filePath': serializer.toJson<String>(filePath),
      'coverPath': serializer.toJson<String?>(coverPath),
      'contentHash': serializer.toJson<String>(contentHash),
      'byteSize': serializer.toJson<int>(byteSize),
      'importedAt': serializer.toJson<DateTime>(importedAt),
      'lastReadAt': serializer.toJson<DateTime?>(lastReadAt),
      'progress': serializer.toJson<double>(progress),
      'lastLocation': serializer.toJson<String?>(lastLocation),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
    };
  }

  LocalBook copyWith({
    String? id,
    String? title,
    String? author,
    String? series,
    Value<bool?> titleFromFile = const Value.absent(),
    Value<String?> seriesPosition = const Value.absent(),
    Value<String?> filenameSeries = const Value.absent(),
    Value<String?> filenameKind = const Value.absent(),
    Value<String?> filenameLabel = const Value.absent(),
    String? filePath,
    Value<String?> coverPath = const Value.absent(),
    String? contentHash,
    int? byteSize,
    DateTime? importedAt,
    Value<DateTime?> lastReadAt = const Value.absent(),
    double? progress,
    Value<String?> lastLocation = const Value.absent(),
    Value<DateTime?> completedAt = const Value.absent(),
  }) => LocalBook(
    id: id ?? this.id,
    title: title ?? this.title,
    author: author ?? this.author,
    series: series ?? this.series,
    titleFromFile: titleFromFile.present
        ? titleFromFile.value
        : this.titleFromFile,
    seriesPosition: seriesPosition.present
        ? seriesPosition.value
        : this.seriesPosition,
    filenameSeries: filenameSeries.present
        ? filenameSeries.value
        : this.filenameSeries,
    filenameKind: filenameKind.present ? filenameKind.value : this.filenameKind,
    filenameLabel: filenameLabel.present
        ? filenameLabel.value
        : this.filenameLabel,
    filePath: filePath ?? this.filePath,
    coverPath: coverPath.present ? coverPath.value : this.coverPath,
    contentHash: contentHash ?? this.contentHash,
    byteSize: byteSize ?? this.byteSize,
    importedAt: importedAt ?? this.importedAt,
    lastReadAt: lastReadAt.present ? lastReadAt.value : this.lastReadAt,
    progress: progress ?? this.progress,
    lastLocation: lastLocation.present ? lastLocation.value : this.lastLocation,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
  );
  LocalBook copyWithCompanion(LocalBooksCompanion data) {
    return LocalBook(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      author: data.author.present ? data.author.value : this.author,
      series: data.series.present ? data.series.value : this.series,
      titleFromFile: data.titleFromFile.present
          ? data.titleFromFile.value
          : this.titleFromFile,
      seriesPosition: data.seriesPosition.present
          ? data.seriesPosition.value
          : this.seriesPosition,
      filenameSeries: data.filenameSeries.present
          ? data.filenameSeries.value
          : this.filenameSeries,
      filenameKind: data.filenameKind.present
          ? data.filenameKind.value
          : this.filenameKind,
      filenameLabel: data.filenameLabel.present
          ? data.filenameLabel.value
          : this.filenameLabel,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      coverPath: data.coverPath.present ? data.coverPath.value : this.coverPath,
      contentHash: data.contentHash.present
          ? data.contentHash.value
          : this.contentHash,
      byteSize: data.byteSize.present ? data.byteSize.value : this.byteSize,
      importedAt: data.importedAt.present
          ? data.importedAt.value
          : this.importedAt,
      lastReadAt: data.lastReadAt.present
          ? data.lastReadAt.value
          : this.lastReadAt,
      progress: data.progress.present ? data.progress.value : this.progress,
      lastLocation: data.lastLocation.present
          ? data.lastLocation.value
          : this.lastLocation,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalBook(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('author: $author, ')
          ..write('series: $series, ')
          ..write('titleFromFile: $titleFromFile, ')
          ..write('seriesPosition: $seriesPosition, ')
          ..write('filenameSeries: $filenameSeries, ')
          ..write('filenameKind: $filenameKind, ')
          ..write('filenameLabel: $filenameLabel, ')
          ..write('filePath: $filePath, ')
          ..write('coverPath: $coverPath, ')
          ..write('contentHash: $contentHash, ')
          ..write('byteSize: $byteSize, ')
          ..write('importedAt: $importedAt, ')
          ..write('lastReadAt: $lastReadAt, ')
          ..write('progress: $progress, ')
          ..write('lastLocation: $lastLocation, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    author,
    series,
    titleFromFile,
    seriesPosition,
    filenameSeries,
    filenameKind,
    filenameLabel,
    filePath,
    coverPath,
    contentHash,
    byteSize,
    importedAt,
    lastReadAt,
    progress,
    lastLocation,
    completedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalBook &&
          other.id == this.id &&
          other.title == this.title &&
          other.author == this.author &&
          other.series == this.series &&
          other.titleFromFile == this.titleFromFile &&
          other.seriesPosition == this.seriesPosition &&
          other.filenameSeries == this.filenameSeries &&
          other.filenameKind == this.filenameKind &&
          other.filenameLabel == this.filenameLabel &&
          other.filePath == this.filePath &&
          other.coverPath == this.coverPath &&
          other.contentHash == this.contentHash &&
          other.byteSize == this.byteSize &&
          other.importedAt == this.importedAt &&
          other.lastReadAt == this.lastReadAt &&
          other.progress == this.progress &&
          other.lastLocation == this.lastLocation &&
          other.completedAt == this.completedAt);
}

class LocalBooksCompanion extends UpdateCompanion<LocalBook> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> author;
  final Value<String> series;
  final Value<bool?> titleFromFile;
  final Value<String?> seriesPosition;
  final Value<String?> filenameSeries;
  final Value<String?> filenameKind;
  final Value<String?> filenameLabel;
  final Value<String> filePath;
  final Value<String?> coverPath;
  final Value<String> contentHash;
  final Value<int> byteSize;
  final Value<DateTime> importedAt;
  final Value<DateTime?> lastReadAt;
  final Value<double> progress;
  final Value<String?> lastLocation;
  final Value<DateTime?> completedAt;
  final Value<int> rowid;
  const LocalBooksCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.author = const Value.absent(),
    this.series = const Value.absent(),
    this.titleFromFile = const Value.absent(),
    this.seriesPosition = const Value.absent(),
    this.filenameSeries = const Value.absent(),
    this.filenameKind = const Value.absent(),
    this.filenameLabel = const Value.absent(),
    this.filePath = const Value.absent(),
    this.coverPath = const Value.absent(),
    this.contentHash = const Value.absent(),
    this.byteSize = const Value.absent(),
    this.importedAt = const Value.absent(),
    this.lastReadAt = const Value.absent(),
    this.progress = const Value.absent(),
    this.lastLocation = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalBooksCompanion.insert({
    required String id,
    required String title,
    this.author = const Value.absent(),
    this.series = const Value.absent(),
    this.titleFromFile = const Value.absent(),
    this.seriesPosition = const Value.absent(),
    this.filenameSeries = const Value.absent(),
    this.filenameKind = const Value.absent(),
    this.filenameLabel = const Value.absent(),
    required String filePath,
    this.coverPath = const Value.absent(),
    required String contentHash,
    required int byteSize,
    required DateTime importedAt,
    this.lastReadAt = const Value.absent(),
    this.progress = const Value.absent(),
    this.lastLocation = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       filePath = Value(filePath),
       contentHash = Value(contentHash),
       byteSize = Value(byteSize),
       importedAt = Value(importedAt);
  static Insertable<LocalBook> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? author,
    Expression<String>? series,
    Expression<bool>? titleFromFile,
    Expression<String>? seriesPosition,
    Expression<String>? filenameSeries,
    Expression<String>? filenameKind,
    Expression<String>? filenameLabel,
    Expression<String>? filePath,
    Expression<String>? coverPath,
    Expression<String>? contentHash,
    Expression<int>? byteSize,
    Expression<DateTime>? importedAt,
    Expression<DateTime>? lastReadAt,
    Expression<double>? progress,
    Expression<String>? lastLocation,
    Expression<DateTime>? completedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (author != null) 'author': author,
      if (series != null) 'series': series,
      if (titleFromFile != null) 'title_from_file': titleFromFile,
      if (seriesPosition != null) 'series_position': seriesPosition,
      if (filenameSeries != null) 'filename_series': filenameSeries,
      if (filenameKind != null) 'filename_kind': filenameKind,
      if (filenameLabel != null) 'filename_label': filenameLabel,
      if (filePath != null) 'file_path': filePath,
      if (coverPath != null) 'cover_path': coverPath,
      if (contentHash != null) 'content_hash': contentHash,
      if (byteSize != null) 'byte_size': byteSize,
      if (importedAt != null) 'imported_at': importedAt,
      if (lastReadAt != null) 'last_read_at': lastReadAt,
      if (progress != null) 'progress': progress,
      if (lastLocation != null) 'last_location': lastLocation,
      if (completedAt != null) 'completed_at': completedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalBooksCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String>? author,
    Value<String>? series,
    Value<bool?>? titleFromFile,
    Value<String?>? seriesPosition,
    Value<String?>? filenameSeries,
    Value<String?>? filenameKind,
    Value<String?>? filenameLabel,
    Value<String>? filePath,
    Value<String?>? coverPath,
    Value<String>? contentHash,
    Value<int>? byteSize,
    Value<DateTime>? importedAt,
    Value<DateTime?>? lastReadAt,
    Value<double>? progress,
    Value<String?>? lastLocation,
    Value<DateTime?>? completedAt,
    Value<int>? rowid,
  }) {
    return LocalBooksCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      author: author ?? this.author,
      series: series ?? this.series,
      titleFromFile: titleFromFile ?? this.titleFromFile,
      seriesPosition: seriesPosition ?? this.seriesPosition,
      filenameSeries: filenameSeries ?? this.filenameSeries,
      filenameKind: filenameKind ?? this.filenameKind,
      filenameLabel: filenameLabel ?? this.filenameLabel,
      filePath: filePath ?? this.filePath,
      coverPath: coverPath ?? this.coverPath,
      contentHash: contentHash ?? this.contentHash,
      byteSize: byteSize ?? this.byteSize,
      importedAt: importedAt ?? this.importedAt,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      progress: progress ?? this.progress,
      lastLocation: lastLocation ?? this.lastLocation,
      completedAt: completedAt ?? this.completedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (author.present) {
      map['author'] = Variable<String>(author.value);
    }
    if (series.present) {
      map['series'] = Variable<String>(series.value);
    }
    if (titleFromFile.present) {
      map['title_from_file'] = Variable<bool>(titleFromFile.value);
    }
    if (seriesPosition.present) {
      map['series_position'] = Variable<String>(seriesPosition.value);
    }
    if (filenameSeries.present) {
      map['filename_series'] = Variable<String>(filenameSeries.value);
    }
    if (filenameKind.present) {
      map['filename_kind'] = Variable<String>(filenameKind.value);
    }
    if (filenameLabel.present) {
      map['filename_label'] = Variable<String>(filenameLabel.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (coverPath.present) {
      map['cover_path'] = Variable<String>(coverPath.value);
    }
    if (contentHash.present) {
      map['content_hash'] = Variable<String>(contentHash.value);
    }
    if (byteSize.present) {
      map['byte_size'] = Variable<int>(byteSize.value);
    }
    if (importedAt.present) {
      map['imported_at'] = Variable<DateTime>(importedAt.value);
    }
    if (lastReadAt.present) {
      map['last_read_at'] = Variable<DateTime>(lastReadAt.value);
    }
    if (progress.present) {
      map['progress'] = Variable<double>(progress.value);
    }
    if (lastLocation.present) {
      map['last_location'] = Variable<String>(lastLocation.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalBooksCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('author: $author, ')
          ..write('series: $series, ')
          ..write('titleFromFile: $titleFromFile, ')
          ..write('seriesPosition: $seriesPosition, ')
          ..write('filenameSeries: $filenameSeries, ')
          ..write('filenameKind: $filenameKind, ')
          ..write('filenameLabel: $filenameLabel, ')
          ..write('filePath: $filePath, ')
          ..write('coverPath: $coverPath, ')
          ..write('contentHash: $contentHash, ')
          ..write('byteSize: $byteSize, ')
          ..write('importedAt: $importedAt, ')
          ..write('lastReadAt: $lastReadAt, ')
          ..write('progress: $progress, ')
          ..write('lastLocation: $lastLocation, ')
          ..write('completedAt: $completedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LibraryCollectionsTable extends LibraryCollections
    with TableInfo<$LibraryCollectionsTable, LibraryCollection> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LibraryCollectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, position];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'library_collections';
  @override
  VerificationContext validateIntegrity(
    Insertable<LibraryCollection> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LibraryCollection map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LibraryCollection(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
    );
  }

  @override
  $LibraryCollectionsTable createAlias(String alias) {
    return $LibraryCollectionsTable(attachedDatabase, alias);
  }
}

class LibraryCollection extends DataClass
    implements Insertable<LibraryCollection> {
  final int id;
  final String name;
  final int position;
  const LibraryCollection({
    required this.id,
    required this.name,
    required this.position,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['position'] = Variable<int>(position);
    return map;
  }

  LibraryCollectionsCompanion toCompanion(bool nullToAbsent) {
    return LibraryCollectionsCompanion(
      id: Value(id),
      name: Value(name),
      position: Value(position),
    );
  }

  factory LibraryCollection.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LibraryCollection(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'position': serializer.toJson<int>(position),
    };
  }

  LibraryCollection copyWith({int? id, String? name, int? position}) =>
      LibraryCollection(
        id: id ?? this.id,
        name: name ?? this.name,
        position: position ?? this.position,
      );
  LibraryCollection copyWithCompanion(LibraryCollectionsCompanion data) {
    return LibraryCollection(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LibraryCollection(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LibraryCollection &&
          other.id == this.id &&
          other.name == this.name &&
          other.position == this.position);
}

class LibraryCollectionsCompanion extends UpdateCompanion<LibraryCollection> {
  final Value<int> id;
  final Value<String> name;
  final Value<int> position;
  const LibraryCollectionsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.position = const Value.absent(),
  });
  LibraryCollectionsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.position = const Value.absent(),
  }) : name = Value(name);
  static Insertable<LibraryCollection> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? position,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (position != null) 'position': position,
    });
  }

  LibraryCollectionsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int>? position,
  }) {
    return LibraryCollectionsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      position: position ?? this.position,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LibraryCollectionsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }
}

class $LibraryCollectionBooksTable extends LibraryCollectionBooks
    with TableInfo<$LibraryCollectionBooksTable, LibraryCollectionBook> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LibraryCollectionBooksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<String> bookId = GeneratedColumn<String>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES local_books (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _collectionIdMeta = const VerificationMeta(
    'collectionId',
  );
  @override
  late final GeneratedColumn<int> collectionId = GeneratedColumn<int>(
    'collection_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES library_collections (id) ON DELETE CASCADE',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [bookId, collectionId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'library_collection_books';
  @override
  VerificationContext validateIntegrity(
    Insertable<LibraryCollectionBook> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('collection_id')) {
      context.handle(
        _collectionIdMeta,
        collectionId.isAcceptableOrUnknown(
          data['collection_id']!,
          _collectionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_collectionIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookId, collectionId};
  @override
  LibraryCollectionBook map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LibraryCollectionBook(
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_id'],
      )!,
      collectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}collection_id'],
      )!,
    );
  }

  @override
  $LibraryCollectionBooksTable createAlias(String alias) {
    return $LibraryCollectionBooksTable(attachedDatabase, alias);
  }
}

class LibraryCollectionBook extends DataClass
    implements Insertable<LibraryCollectionBook> {
  final String bookId;
  final int collectionId;
  const LibraryCollectionBook({
    required this.bookId,
    required this.collectionId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_id'] = Variable<String>(bookId);
    map['collection_id'] = Variable<int>(collectionId);
    return map;
  }

  LibraryCollectionBooksCompanion toCompanion(bool nullToAbsent) {
    return LibraryCollectionBooksCompanion(
      bookId: Value(bookId),
      collectionId: Value(collectionId),
    );
  }

  factory LibraryCollectionBook.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LibraryCollectionBook(
      bookId: serializer.fromJson<String>(json['bookId']),
      collectionId: serializer.fromJson<int>(json['collectionId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookId': serializer.toJson<String>(bookId),
      'collectionId': serializer.toJson<int>(collectionId),
    };
  }

  LibraryCollectionBook copyWith({String? bookId, int? collectionId}) =>
      LibraryCollectionBook(
        bookId: bookId ?? this.bookId,
        collectionId: collectionId ?? this.collectionId,
      );
  LibraryCollectionBook copyWithCompanion(
    LibraryCollectionBooksCompanion data,
  ) {
    return LibraryCollectionBook(
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      collectionId: data.collectionId.present
          ? data.collectionId.value
          : this.collectionId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LibraryCollectionBook(')
          ..write('bookId: $bookId, ')
          ..write('collectionId: $collectionId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(bookId, collectionId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LibraryCollectionBook &&
          other.bookId == this.bookId &&
          other.collectionId == this.collectionId);
}

class LibraryCollectionBooksCompanion
    extends UpdateCompanion<LibraryCollectionBook> {
  final Value<String> bookId;
  final Value<int> collectionId;
  final Value<int> rowid;
  const LibraryCollectionBooksCompanion({
    this.bookId = const Value.absent(),
    this.collectionId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LibraryCollectionBooksCompanion.insert({
    required String bookId,
    required int collectionId,
    this.rowid = const Value.absent(),
  }) : bookId = Value(bookId),
       collectionId = Value(collectionId);
  static Insertable<LibraryCollectionBook> custom({
    Expression<String>? bookId,
    Expression<int>? collectionId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookId != null) 'book_id': bookId,
      if (collectionId != null) 'collection_id': collectionId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LibraryCollectionBooksCompanion copyWith({
    Value<String>? bookId,
    Value<int>? collectionId,
    Value<int>? rowid,
  }) {
    return LibraryCollectionBooksCompanion(
      bookId: bookId ?? this.bookId,
      collectionId: collectionId ?? this.collectionId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookId.present) {
      map['book_id'] = Variable<String>(bookId.value);
    }
    if (collectionId.present) {
      map['collection_id'] = Variable<int>(collectionId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LibraryCollectionBooksCompanion(')
          ..write('bookId: $bookId, ')
          ..write('collectionId: $collectionId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LibraryPreferencesTable extends LibraryPreferences
    with TableInfo<$LibraryPreferencesTable, LibraryPreference> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LibraryPreferencesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [name, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'library_preferences';
  @override
  VerificationContext validateIntegrity(
    Insertable<LibraryPreference> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {name};
  @override
  LibraryPreference map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LibraryPreference(
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $LibraryPreferencesTable createAlias(String alias) {
    return $LibraryPreferencesTable(attachedDatabase, alias);
  }
}

class LibraryPreference extends DataClass
    implements Insertable<LibraryPreference> {
  final String name;
  final String value;
  const LibraryPreference({required this.name, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['name'] = Variable<String>(name);
    map['value'] = Variable<String>(value);
    return map;
  }

  LibraryPreferencesCompanion toCompanion(bool nullToAbsent) {
    return LibraryPreferencesCompanion(name: Value(name), value: Value(value));
  }

  factory LibraryPreference.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LibraryPreference(
      name: serializer.fromJson<String>(json['name']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'name': serializer.toJson<String>(name),
      'value': serializer.toJson<String>(value),
    };
  }

  LibraryPreference copyWith({String? name, String? value}) =>
      LibraryPreference(name: name ?? this.name, value: value ?? this.value);
  LibraryPreference copyWithCompanion(LibraryPreferencesCompanion data) {
    return LibraryPreference(
      name: data.name.present ? data.name.value : this.name,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LibraryPreference(')
          ..write('name: $name, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(name, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LibraryPreference &&
          other.name == this.name &&
          other.value == this.value);
}

class LibraryPreferencesCompanion extends UpdateCompanion<LibraryPreference> {
  final Value<String> name;
  final Value<String> value;
  final Value<int> rowid;
  const LibraryPreferencesCompanion({
    this.name = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LibraryPreferencesCompanion.insert({
    required String name,
    required String value,
    this.rowid = const Value.absent(),
  }) : name = Value(name),
       value = Value(value);
  static Insertable<LibraryPreference> custom({
    Expression<String>? name,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (name != null) 'name': name,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LibraryPreferencesCompanion copyWith({
    Value<String>? name,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return LibraryPreferencesCompanion(
      name: name ?? this.name,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LibraryPreferencesCompanion(')
          ..write('name: $name, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SeriesOverridesTable extends SeriesOverrides
    with TableInfo<$SeriesOverridesTable, SeriesOverride> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SeriesOverridesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<String> bookId = GeneratedColumn<String>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES local_books (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authorMeta = const VerificationMeta('author');
  @override
  late final GeneratedColumn<String> author = GeneratedColumn<String>(
    'author',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _volumeMeta = const VerificationMeta('volume');
  @override
  late final GeneratedColumn<int> volume = GeneratedColumn<int>(
    'volume',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _volumeLabelMeta = const VerificationMeta(
    'volumeLabel',
  );
  @override
  late final GeneratedColumn<String> volumeLabel = GeneratedColumn<String>(
    'volume_label',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    bookId,
    name,
    author,
    volume,
    volumeLabel,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'series_overrides';
  @override
  VerificationContext validateIntegrity(
    Insertable<SeriesOverride> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('author')) {
      context.handle(
        _authorMeta,
        author.isAcceptableOrUnknown(data['author']!, _authorMeta),
      );
    } else if (isInserting) {
      context.missing(_authorMeta);
    }
    if (data.containsKey('volume')) {
      context.handle(
        _volumeMeta,
        volume.isAcceptableOrUnknown(data['volume']!, _volumeMeta),
      );
    }
    if (data.containsKey('volume_label')) {
      context.handle(
        _volumeLabelMeta,
        volumeLabel.isAcceptableOrUnknown(
          data['volume_label']!,
          _volumeLabelMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookId};
  @override
  SeriesOverride map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SeriesOverride(
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      author: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}author'],
      )!,
      volume: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}volume'],
      ),
      volumeLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}volume_label'],
      ),
    );
  }

  @override
  $SeriesOverridesTable createAlias(String alias) {
    return $SeriesOverridesTable(attachedDatabase, alias);
  }
}

class SeriesOverride extends DataClass implements Insertable<SeriesOverride> {
  final String bookId;
  final String name;
  final String author;
  final int? volume;
  final String? volumeLabel;
  const SeriesOverride({
    required this.bookId,
    required this.name,
    required this.author,
    this.volume,
    this.volumeLabel,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_id'] = Variable<String>(bookId);
    map['name'] = Variable<String>(name);
    map['author'] = Variable<String>(author);
    if (!nullToAbsent || volume != null) {
      map['volume'] = Variable<int>(volume);
    }
    if (!nullToAbsent || volumeLabel != null) {
      map['volume_label'] = Variable<String>(volumeLabel);
    }
    return map;
  }

  SeriesOverridesCompanion toCompanion(bool nullToAbsent) {
    return SeriesOverridesCompanion(
      bookId: Value(bookId),
      name: Value(name),
      author: Value(author),
      volume: volume == null && nullToAbsent
          ? const Value.absent()
          : Value(volume),
      volumeLabel: volumeLabel == null && nullToAbsent
          ? const Value.absent()
          : Value(volumeLabel),
    );
  }

  factory SeriesOverride.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SeriesOverride(
      bookId: serializer.fromJson<String>(json['bookId']),
      name: serializer.fromJson<String>(json['name']),
      author: serializer.fromJson<String>(json['author']),
      volume: serializer.fromJson<int?>(json['volume']),
      volumeLabel: serializer.fromJson<String?>(json['volumeLabel']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookId': serializer.toJson<String>(bookId),
      'name': serializer.toJson<String>(name),
      'author': serializer.toJson<String>(author),
      'volume': serializer.toJson<int?>(volume),
      'volumeLabel': serializer.toJson<String?>(volumeLabel),
    };
  }

  SeriesOverride copyWith({
    String? bookId,
    String? name,
    String? author,
    Value<int?> volume = const Value.absent(),
    Value<String?> volumeLabel = const Value.absent(),
  }) => SeriesOverride(
    bookId: bookId ?? this.bookId,
    name: name ?? this.name,
    author: author ?? this.author,
    volume: volume.present ? volume.value : this.volume,
    volumeLabel: volumeLabel.present ? volumeLabel.value : this.volumeLabel,
  );
  SeriesOverride copyWithCompanion(SeriesOverridesCompanion data) {
    return SeriesOverride(
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      name: data.name.present ? data.name.value : this.name,
      author: data.author.present ? data.author.value : this.author,
      volume: data.volume.present ? data.volume.value : this.volume,
      volumeLabel: data.volumeLabel.present
          ? data.volumeLabel.value
          : this.volumeLabel,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SeriesOverride(')
          ..write('bookId: $bookId, ')
          ..write('name: $name, ')
          ..write('author: $author, ')
          ..write('volume: $volume, ')
          ..write('volumeLabel: $volumeLabel')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(bookId, name, author, volume, volumeLabel);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SeriesOverride &&
          other.bookId == this.bookId &&
          other.name == this.name &&
          other.author == this.author &&
          other.volume == this.volume &&
          other.volumeLabel == this.volumeLabel);
}

class SeriesOverridesCompanion extends UpdateCompanion<SeriesOverride> {
  final Value<String> bookId;
  final Value<String> name;
  final Value<String> author;
  final Value<int?> volume;
  final Value<String?> volumeLabel;
  final Value<int> rowid;
  const SeriesOverridesCompanion({
    this.bookId = const Value.absent(),
    this.name = const Value.absent(),
    this.author = const Value.absent(),
    this.volume = const Value.absent(),
    this.volumeLabel = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SeriesOverridesCompanion.insert({
    required String bookId,
    required String name,
    required String author,
    this.volume = const Value.absent(),
    this.volumeLabel = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : bookId = Value(bookId),
       name = Value(name),
       author = Value(author);
  static Insertable<SeriesOverride> custom({
    Expression<String>? bookId,
    Expression<String>? name,
    Expression<String>? author,
    Expression<int>? volume,
    Expression<String>? volumeLabel,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookId != null) 'book_id': bookId,
      if (name != null) 'name': name,
      if (author != null) 'author': author,
      if (volume != null) 'volume': volume,
      if (volumeLabel != null) 'volume_label': volumeLabel,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SeriesOverridesCompanion copyWith({
    Value<String>? bookId,
    Value<String>? name,
    Value<String>? author,
    Value<int?>? volume,
    Value<String?>? volumeLabel,
    Value<int>? rowid,
  }) {
    return SeriesOverridesCompanion(
      bookId: bookId ?? this.bookId,
      name: name ?? this.name,
      author: author ?? this.author,
      volume: volume ?? this.volume,
      volumeLabel: volumeLabel ?? this.volumeLabel,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookId.present) {
      map['book_id'] = Variable<String>(bookId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (author.present) {
      map['author'] = Variable<String>(author.value);
    }
    if (volume.present) {
      map['volume'] = Variable<int>(volume.value);
    }
    if (volumeLabel.present) {
      map['volume_label'] = Variable<String>(volumeLabel.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SeriesOverridesCompanion(')
          ..write('bookId: $bookId, ')
          ..write('name: $name, ')
          ..write('author: $author, ')
          ..write('volume: $volume, ')
          ..write('volumeLabel: $volumeLabel, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$LibraryDatabase extends GeneratedDatabase {
  _$LibraryDatabase(QueryExecutor e) : super(e);
  $LibraryDatabaseManager get managers => $LibraryDatabaseManager(this);
  late final $LocalBooksTable localBooks = $LocalBooksTable(this);
  late final $LibraryCollectionsTable libraryCollections =
      $LibraryCollectionsTable(this);
  late final $LibraryCollectionBooksTable libraryCollectionBooks =
      $LibraryCollectionBooksTable(this);
  late final $LibraryPreferencesTable libraryPreferences =
      $LibraryPreferencesTable(this);
  late final $SeriesOverridesTable seriesOverrides = $SeriesOverridesTable(
    this,
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    localBooks,
    libraryCollections,
    libraryCollectionBooks,
    libraryPreferences,
    seriesOverrides,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'local_books',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [
        TableUpdate('library_collection_books', kind: UpdateKind.delete),
      ],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'library_collections',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [
        TableUpdate('library_collection_books', kind: UpdateKind.delete),
      ],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'local_books',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('series_overrides', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$LocalBooksTableCreateCompanionBuilder =
    LocalBooksCompanion Function({
      required String id,
      required String title,
      Value<String> author,
      Value<String> series,
      Value<bool?> titleFromFile,
      Value<String?> seriesPosition,
      Value<String?> filenameSeries,
      Value<String?> filenameKind,
      Value<String?> filenameLabel,
      required String filePath,
      Value<String?> coverPath,
      required String contentHash,
      required int byteSize,
      required DateTime importedAt,
      Value<DateTime?> lastReadAt,
      Value<double> progress,
      Value<String?> lastLocation,
      Value<DateTime?> completedAt,
      Value<int> rowid,
    });
typedef $$LocalBooksTableUpdateCompanionBuilder =
    LocalBooksCompanion Function({
      Value<String> id,
      Value<String> title,
      Value<String> author,
      Value<String> series,
      Value<bool?> titleFromFile,
      Value<String?> seriesPosition,
      Value<String?> filenameSeries,
      Value<String?> filenameKind,
      Value<String?> filenameLabel,
      Value<String> filePath,
      Value<String?> coverPath,
      Value<String> contentHash,
      Value<int> byteSize,
      Value<DateTime> importedAt,
      Value<DateTime?> lastReadAt,
      Value<double> progress,
      Value<String?> lastLocation,
      Value<DateTime?> completedAt,
      Value<int> rowid,
    });

final class $$LocalBooksTableReferences
    extends BaseReferences<_$LibraryDatabase, $LocalBooksTable, LocalBook> {
  $$LocalBooksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<
    $LibraryCollectionBooksTable,
    List<LibraryCollectionBook>
  >
  _libraryCollectionBooksRefsTable(_$LibraryDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.libraryCollectionBooks,
        aliasName: 'local_books__id__library_collection_books__book_id',
      );

  $$LibraryCollectionBooksTableProcessedTableManager
  get libraryCollectionBooksRefs {
    final manager = $$LibraryCollectionBooksTableTableManager(
      $_db,
      $_db.libraryCollectionBooks,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _libraryCollectionBooksRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SeriesOverridesTable, List<SeriesOverride>>
  _seriesOverridesRefsTable(_$LibraryDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.seriesOverrides,
        aliasName: 'local_books__id__series_overrides__book_id',
      );

  $$SeriesOverridesTableProcessedTableManager get seriesOverridesRefs {
    final manager = $$SeriesOverridesTableTableManager(
      $_db,
      $_db.seriesOverrides,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _seriesOverridesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LocalBooksTableFilterComposer
    extends Composer<_$LibraryDatabase, $LocalBooksTable> {
  $$LocalBooksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get series => $composableBuilder(
    column: $table.series,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get titleFromFile => $composableBuilder(
    column: $table.titleFromFile,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get seriesPosition => $composableBuilder(
    column: $table.seriesPosition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filenameSeries => $composableBuilder(
    column: $table.filenameSeries,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filenameKind => $composableBuilder(
    column: $table.filenameKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filenameLabel => $composableBuilder(
    column: $table.filenameLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverPath => $composableBuilder(
    column: $table.coverPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get byteSize => $composableBuilder(
    column: $table.byteSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastReadAt => $composableBuilder(
    column: $table.lastReadAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastLocation => $composableBuilder(
    column: $table.lastLocation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> libraryCollectionBooksRefs(
    Expression<bool> Function($$LibraryCollectionBooksTableFilterComposer f) f,
  ) {
    final $$LibraryCollectionBooksTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.libraryCollectionBooks,
          getReferencedColumn: (t) => t.bookId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LibraryCollectionBooksTableFilterComposer(
                $db: $db,
                $table: $db.libraryCollectionBooks,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> seriesOverridesRefs(
    Expression<bool> Function($$SeriesOverridesTableFilterComposer f) f,
  ) {
    final $$SeriesOverridesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.seriesOverrides,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SeriesOverridesTableFilterComposer(
            $db: $db,
            $table: $db.seriesOverrides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LocalBooksTableOrderingComposer
    extends Composer<_$LibraryDatabase, $LocalBooksTable> {
  $$LocalBooksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get series => $composableBuilder(
    column: $table.series,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get titleFromFile => $composableBuilder(
    column: $table.titleFromFile,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get seriesPosition => $composableBuilder(
    column: $table.seriesPosition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filenameSeries => $composableBuilder(
    column: $table.filenameSeries,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filenameKind => $composableBuilder(
    column: $table.filenameKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filenameLabel => $composableBuilder(
    column: $table.filenameLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverPath => $composableBuilder(
    column: $table.coverPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get byteSize => $composableBuilder(
    column: $table.byteSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastReadAt => $composableBuilder(
    column: $table.lastReadAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastLocation => $composableBuilder(
    column: $table.lastLocation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalBooksTableAnnotationComposer
    extends Composer<_$LibraryDatabase, $LocalBooksTable> {
  $$LocalBooksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get author =>
      $composableBuilder(column: $table.author, builder: (column) => column);

  GeneratedColumn<String> get series =>
      $composableBuilder(column: $table.series, builder: (column) => column);

  GeneratedColumn<bool> get titleFromFile => $composableBuilder(
    column: $table.titleFromFile,
    builder: (column) => column,
  );

  GeneratedColumn<String> get seriesPosition => $composableBuilder(
    column: $table.seriesPosition,
    builder: (column) => column,
  );

  GeneratedColumn<String> get filenameSeries => $composableBuilder(
    column: $table.filenameSeries,
    builder: (column) => column,
  );

  GeneratedColumn<String> get filenameKind => $composableBuilder(
    column: $table.filenameKind,
    builder: (column) => column,
  );

  GeneratedColumn<String> get filenameLabel => $composableBuilder(
    column: $table.filenameLabel,
    builder: (column) => column,
  );

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<String> get coverPath =>
      $composableBuilder(column: $table.coverPath, builder: (column) => column);

  GeneratedColumn<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => column,
  );

  GeneratedColumn<int> get byteSize =>
      $composableBuilder(column: $table.byteSize, builder: (column) => column);

  GeneratedColumn<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get lastReadAt => $composableBuilder(
    column: $table.lastReadAt,
    builder: (column) => column,
  );

  GeneratedColumn<double> get progress =>
      $composableBuilder(column: $table.progress, builder: (column) => column);

  GeneratedColumn<String> get lastLocation => $composableBuilder(
    column: $table.lastLocation,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  Expression<T> libraryCollectionBooksRefs<T extends Object>(
    Expression<T> Function($$LibraryCollectionBooksTableAnnotationComposer a) f,
  ) {
    final $$LibraryCollectionBooksTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.libraryCollectionBooks,
          getReferencedColumn: (t) => t.bookId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LibraryCollectionBooksTableAnnotationComposer(
                $db: $db,
                $table: $db.libraryCollectionBooks,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> seriesOverridesRefs<T extends Object>(
    Expression<T> Function($$SeriesOverridesTableAnnotationComposer a) f,
  ) {
    final $$SeriesOverridesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.seriesOverrides,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SeriesOverridesTableAnnotationComposer(
            $db: $db,
            $table: $db.seriesOverrides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LocalBooksTableTableManager
    extends
        RootTableManager<
          _$LibraryDatabase,
          $LocalBooksTable,
          LocalBook,
          $$LocalBooksTableFilterComposer,
          $$LocalBooksTableOrderingComposer,
          $$LocalBooksTableAnnotationComposer,
          $$LocalBooksTableCreateCompanionBuilder,
          $$LocalBooksTableUpdateCompanionBuilder,
          (LocalBook, $$LocalBooksTableReferences),
          LocalBook,
          PrefetchHooks Function({
            bool libraryCollectionBooksRefs,
            bool seriesOverridesRefs,
          })
        > {
  $$LocalBooksTableTableManager(_$LibraryDatabase db, $LocalBooksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalBooksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalBooksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalBooksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> author = const Value.absent(),
                Value<String> series = const Value.absent(),
                Value<bool?> titleFromFile = const Value.absent(),
                Value<String?> seriesPosition = const Value.absent(),
                Value<String?> filenameSeries = const Value.absent(),
                Value<String?> filenameKind = const Value.absent(),
                Value<String?> filenameLabel = const Value.absent(),
                Value<String> filePath = const Value.absent(),
                Value<String?> coverPath = const Value.absent(),
                Value<String> contentHash = const Value.absent(),
                Value<int> byteSize = const Value.absent(),
                Value<DateTime> importedAt = const Value.absent(),
                Value<DateTime?> lastReadAt = const Value.absent(),
                Value<double> progress = const Value.absent(),
                Value<String?> lastLocation = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalBooksCompanion(
                id: id,
                title: title,
                author: author,
                series: series,
                titleFromFile: titleFromFile,
                seriesPosition: seriesPosition,
                filenameSeries: filenameSeries,
                filenameKind: filenameKind,
                filenameLabel: filenameLabel,
                filePath: filePath,
                coverPath: coverPath,
                contentHash: contentHash,
                byteSize: byteSize,
                importedAt: importedAt,
                lastReadAt: lastReadAt,
                progress: progress,
                lastLocation: lastLocation,
                completedAt: completedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                Value<String> author = const Value.absent(),
                Value<String> series = const Value.absent(),
                Value<bool?> titleFromFile = const Value.absent(),
                Value<String?> seriesPosition = const Value.absent(),
                Value<String?> filenameSeries = const Value.absent(),
                Value<String?> filenameKind = const Value.absent(),
                Value<String?> filenameLabel = const Value.absent(),
                required String filePath,
                Value<String?> coverPath = const Value.absent(),
                required String contentHash,
                required int byteSize,
                required DateTime importedAt,
                Value<DateTime?> lastReadAt = const Value.absent(),
                Value<double> progress = const Value.absent(),
                Value<String?> lastLocation = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalBooksCompanion.insert(
                id: id,
                title: title,
                author: author,
                series: series,
                titleFromFile: titleFromFile,
                seriesPosition: seriesPosition,
                filenameSeries: filenameSeries,
                filenameKind: filenameKind,
                filenameLabel: filenameLabel,
                filePath: filePath,
                coverPath: coverPath,
                contentHash: contentHash,
                byteSize: byteSize,
                importedAt: importedAt,
                lastReadAt: lastReadAt,
                progress: progress,
                lastLocation: lastLocation,
                completedAt: completedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$LocalBooksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                libraryCollectionBooksRefs = false,
                seriesOverridesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (libraryCollectionBooksRefs) db.libraryCollectionBooks,
                    if (seriesOverridesRefs) db.seriesOverrides,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (libraryCollectionBooksRefs)
                        await $_getPrefetchedData<
                          LocalBook,
                          $LocalBooksTable,
                          LibraryCollectionBook
                        >(
                          currentTable: table,
                          referencedTable: $$LocalBooksTableReferences
                              ._libraryCollectionBooksRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$LocalBooksTableReferences(
                                db,
                                table,
                                p0,
                              ).libraryCollectionBooksRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.bookId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (seriesOverridesRefs)
                        await $_getPrefetchedData<
                          LocalBook,
                          $LocalBooksTable,
                          SeriesOverride
                        >(
                          currentTable: table,
                          referencedTable: $$LocalBooksTableReferences
                              ._seriesOverridesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$LocalBooksTableReferences(
                                db,
                                table,
                                p0,
                              ).seriesOverridesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.bookId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$LocalBooksTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDatabase,
      $LocalBooksTable,
      LocalBook,
      $$LocalBooksTableFilterComposer,
      $$LocalBooksTableOrderingComposer,
      $$LocalBooksTableAnnotationComposer,
      $$LocalBooksTableCreateCompanionBuilder,
      $$LocalBooksTableUpdateCompanionBuilder,
      (LocalBook, $$LocalBooksTableReferences),
      LocalBook,
      PrefetchHooks Function({
        bool libraryCollectionBooksRefs,
        bool seriesOverridesRefs,
      })
    >;
typedef $$LibraryCollectionsTableCreateCompanionBuilder =
    LibraryCollectionsCompanion Function({
      Value<int> id,
      required String name,
      Value<int> position,
    });
typedef $$LibraryCollectionsTableUpdateCompanionBuilder =
    LibraryCollectionsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<int> position,
    });

final class $$LibraryCollectionsTableReferences
    extends
        BaseReferences<
          _$LibraryDatabase,
          $LibraryCollectionsTable,
          LibraryCollection
        > {
  $$LibraryCollectionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<
    $LibraryCollectionBooksTable,
    List<LibraryCollectionBook>
  >
  _libraryCollectionBooksRefsTable(_$LibraryDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.libraryCollectionBooks,
        aliasName:
            'library_collections__id__library_collection_books__collection_id',
      );

  $$LibraryCollectionBooksTableProcessedTableManager
  get libraryCollectionBooksRefs {
    final manager = $$LibraryCollectionBooksTableTableManager(
      $_db,
      $_db.libraryCollectionBooks,
    ).filter((f) => f.collectionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _libraryCollectionBooksRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LibraryCollectionsTableFilterComposer
    extends Composer<_$LibraryDatabase, $LibraryCollectionsTable> {
  $$LibraryCollectionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> libraryCollectionBooksRefs(
    Expression<bool> Function($$LibraryCollectionBooksTableFilterComposer f) f,
  ) {
    final $$LibraryCollectionBooksTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.libraryCollectionBooks,
          getReferencedColumn: (t) => t.collectionId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LibraryCollectionBooksTableFilterComposer(
                $db: $db,
                $table: $db.libraryCollectionBooks,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$LibraryCollectionsTableOrderingComposer
    extends Composer<_$LibraryDatabase, $LibraryCollectionsTable> {
  $$LibraryCollectionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LibraryCollectionsTableAnnotationComposer
    extends Composer<_$LibraryDatabase, $LibraryCollectionsTable> {
  $$LibraryCollectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  Expression<T> libraryCollectionBooksRefs<T extends Object>(
    Expression<T> Function($$LibraryCollectionBooksTableAnnotationComposer a) f,
  ) {
    final $$LibraryCollectionBooksTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.libraryCollectionBooks,
          getReferencedColumn: (t) => t.collectionId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LibraryCollectionBooksTableAnnotationComposer(
                $db: $db,
                $table: $db.libraryCollectionBooks,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$LibraryCollectionsTableTableManager
    extends
        RootTableManager<
          _$LibraryDatabase,
          $LibraryCollectionsTable,
          LibraryCollection,
          $$LibraryCollectionsTableFilterComposer,
          $$LibraryCollectionsTableOrderingComposer,
          $$LibraryCollectionsTableAnnotationComposer,
          $$LibraryCollectionsTableCreateCompanionBuilder,
          $$LibraryCollectionsTableUpdateCompanionBuilder,
          (LibraryCollection, $$LibraryCollectionsTableReferences),
          LibraryCollection,
          PrefetchHooks Function({bool libraryCollectionBooksRefs})
        > {
  $$LibraryCollectionsTableTableManager(
    _$LibraryDatabase db,
    $LibraryCollectionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LibraryCollectionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LibraryCollectionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LibraryCollectionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> position = const Value.absent(),
              }) => LibraryCollectionsCompanion(
                id: id,
                name: name,
                position: position,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<int> position = const Value.absent(),
              }) => LibraryCollectionsCompanion.insert(
                id: id,
                name: name,
                position: position,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$LibraryCollectionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({libraryCollectionBooksRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (libraryCollectionBooksRefs) db.libraryCollectionBooks,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (libraryCollectionBooksRefs)
                    await $_getPrefetchedData<
                      LibraryCollection,
                      $LibraryCollectionsTable,
                      LibraryCollectionBook
                    >(
                      currentTable: table,
                      referencedTable: $$LibraryCollectionsTableReferences
                          ._libraryCollectionBooksRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$LibraryCollectionsTableReferences(
                            db,
                            table,
                            p0,
                          ).libraryCollectionBooksRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where(
                            (e) => e.collectionId == item.id,
                          ),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$LibraryCollectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDatabase,
      $LibraryCollectionsTable,
      LibraryCollection,
      $$LibraryCollectionsTableFilterComposer,
      $$LibraryCollectionsTableOrderingComposer,
      $$LibraryCollectionsTableAnnotationComposer,
      $$LibraryCollectionsTableCreateCompanionBuilder,
      $$LibraryCollectionsTableUpdateCompanionBuilder,
      (LibraryCollection, $$LibraryCollectionsTableReferences),
      LibraryCollection,
      PrefetchHooks Function({bool libraryCollectionBooksRefs})
    >;
typedef $$LibraryCollectionBooksTableCreateCompanionBuilder =
    LibraryCollectionBooksCompanion Function({
      required String bookId,
      required int collectionId,
      Value<int> rowid,
    });
typedef $$LibraryCollectionBooksTableUpdateCompanionBuilder =
    LibraryCollectionBooksCompanion Function({
      Value<String> bookId,
      Value<int> collectionId,
      Value<int> rowid,
    });

final class $$LibraryCollectionBooksTableReferences
    extends
        BaseReferences<
          _$LibraryDatabase,
          $LibraryCollectionBooksTable,
          LibraryCollectionBook
        > {
  $$LibraryCollectionBooksTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $LocalBooksTable _bookIdTable(_$LibraryDatabase db) => db.localBooks
      .createAlias('library_collection_books__book_id__local_books__id');

  $$LocalBooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<String>('book_id')!;

    final manager = $$LocalBooksTableTableManager(
      $_db,
      $_db.localBooks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $LibraryCollectionsTable _collectionIdTable(_$LibraryDatabase db) =>
      db.libraryCollections.createAlias(
        'library_collection_books__collection_id__library_collections__id',
      );

  $$LibraryCollectionsTableProcessedTableManager get collectionId {
    final $_column = $_itemColumn<int>('collection_id')!;

    final manager = $$LibraryCollectionsTableTableManager(
      $_db,
      $_db.libraryCollections,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_collectionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LibraryCollectionBooksTableFilterComposer
    extends Composer<_$LibraryDatabase, $LibraryCollectionBooksTable> {
  $$LibraryCollectionBooksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$LocalBooksTableFilterComposer get bookId {
    final $$LocalBooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.localBooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalBooksTableFilterComposer(
            $db: $db,
            $table: $db.localBooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LibraryCollectionsTableFilterComposer get collectionId {
    final $$LibraryCollectionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.collectionId,
      referencedTable: $db.libraryCollections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LibraryCollectionsTableFilterComposer(
            $db: $db,
            $table: $db.libraryCollections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LibraryCollectionBooksTableOrderingComposer
    extends Composer<_$LibraryDatabase, $LibraryCollectionBooksTable> {
  $$LibraryCollectionBooksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$LocalBooksTableOrderingComposer get bookId {
    final $$LocalBooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.localBooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalBooksTableOrderingComposer(
            $db: $db,
            $table: $db.localBooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LibraryCollectionsTableOrderingComposer get collectionId {
    final $$LibraryCollectionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.collectionId,
      referencedTable: $db.libraryCollections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LibraryCollectionsTableOrderingComposer(
            $db: $db,
            $table: $db.libraryCollections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LibraryCollectionBooksTableAnnotationComposer
    extends Composer<_$LibraryDatabase, $LibraryCollectionBooksTable> {
  $$LibraryCollectionBooksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$LocalBooksTableAnnotationComposer get bookId {
    final $$LocalBooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.localBooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalBooksTableAnnotationComposer(
            $db: $db,
            $table: $db.localBooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LibraryCollectionsTableAnnotationComposer get collectionId {
    final $$LibraryCollectionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.collectionId,
          referencedTable: $db.libraryCollections,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LibraryCollectionsTableAnnotationComposer(
                $db: $db,
                $table: $db.libraryCollections,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LibraryCollectionBooksTableTableManager
    extends
        RootTableManager<
          _$LibraryDatabase,
          $LibraryCollectionBooksTable,
          LibraryCollectionBook,
          $$LibraryCollectionBooksTableFilterComposer,
          $$LibraryCollectionBooksTableOrderingComposer,
          $$LibraryCollectionBooksTableAnnotationComposer,
          $$LibraryCollectionBooksTableCreateCompanionBuilder,
          $$LibraryCollectionBooksTableUpdateCompanionBuilder,
          (LibraryCollectionBook, $$LibraryCollectionBooksTableReferences),
          LibraryCollectionBook,
          PrefetchHooks Function({bool bookId, bool collectionId})
        > {
  $$LibraryCollectionBooksTableTableManager(
    _$LibraryDatabase db,
    $LibraryCollectionBooksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LibraryCollectionBooksTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LibraryCollectionBooksTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LibraryCollectionBooksTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> bookId = const Value.absent(),
                Value<int> collectionId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LibraryCollectionBooksCompanion(
                bookId: bookId,
                collectionId: collectionId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String bookId,
                required int collectionId,
                Value<int> rowid = const Value.absent(),
              }) => LibraryCollectionBooksCompanion.insert(
                bookId: bookId,
                collectionId: collectionId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$LibraryCollectionBooksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({bookId = false, collectionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (bookId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.bookId,
                                referencedTable:
                                    $$LibraryCollectionBooksTableReferences
                                        ._bookIdTable(db),
                                referencedColumn:
                                    $$LibraryCollectionBooksTableReferences
                                        ._bookIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (collectionId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.collectionId,
                                referencedTable:
                                    $$LibraryCollectionBooksTableReferences
                                        ._collectionIdTable(db),
                                referencedColumn:
                                    $$LibraryCollectionBooksTableReferences
                                        ._collectionIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$LibraryCollectionBooksTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDatabase,
      $LibraryCollectionBooksTable,
      LibraryCollectionBook,
      $$LibraryCollectionBooksTableFilterComposer,
      $$LibraryCollectionBooksTableOrderingComposer,
      $$LibraryCollectionBooksTableAnnotationComposer,
      $$LibraryCollectionBooksTableCreateCompanionBuilder,
      $$LibraryCollectionBooksTableUpdateCompanionBuilder,
      (LibraryCollectionBook, $$LibraryCollectionBooksTableReferences),
      LibraryCollectionBook,
      PrefetchHooks Function({bool bookId, bool collectionId})
    >;
typedef $$LibraryPreferencesTableCreateCompanionBuilder =
    LibraryPreferencesCompanion Function({
      required String name,
      required String value,
      Value<int> rowid,
    });
typedef $$LibraryPreferencesTableUpdateCompanionBuilder =
    LibraryPreferencesCompanion Function({
      Value<String> name,
      Value<String> value,
      Value<int> rowid,
    });

class $$LibraryPreferencesTableFilterComposer
    extends Composer<_$LibraryDatabase, $LibraryPreferencesTable> {
  $$LibraryPreferencesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LibraryPreferencesTableOrderingComposer
    extends Composer<_$LibraryDatabase, $LibraryPreferencesTable> {
  $$LibraryPreferencesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LibraryPreferencesTableAnnotationComposer
    extends Composer<_$LibraryDatabase, $LibraryPreferencesTable> {
  $$LibraryPreferencesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$LibraryPreferencesTableTableManager
    extends
        RootTableManager<
          _$LibraryDatabase,
          $LibraryPreferencesTable,
          LibraryPreference,
          $$LibraryPreferencesTableFilterComposer,
          $$LibraryPreferencesTableOrderingComposer,
          $$LibraryPreferencesTableAnnotationComposer,
          $$LibraryPreferencesTableCreateCompanionBuilder,
          $$LibraryPreferencesTableUpdateCompanionBuilder,
          (
            LibraryPreference,
            BaseReferences<
              _$LibraryDatabase,
              $LibraryPreferencesTable,
              LibraryPreference
            >,
          ),
          LibraryPreference,
          PrefetchHooks Function()
        > {
  $$LibraryPreferencesTableTableManager(
    _$LibraryDatabase db,
    $LibraryPreferencesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LibraryPreferencesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LibraryPreferencesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LibraryPreferencesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> name = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LibraryPreferencesCompanion(
                name: name,
                value: value,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String name,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => LibraryPreferencesCompanion.insert(
                name: name,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LibraryPreferencesTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDatabase,
      $LibraryPreferencesTable,
      LibraryPreference,
      $$LibraryPreferencesTableFilterComposer,
      $$LibraryPreferencesTableOrderingComposer,
      $$LibraryPreferencesTableAnnotationComposer,
      $$LibraryPreferencesTableCreateCompanionBuilder,
      $$LibraryPreferencesTableUpdateCompanionBuilder,
      (
        LibraryPreference,
        BaseReferences<
          _$LibraryDatabase,
          $LibraryPreferencesTable,
          LibraryPreference
        >,
      ),
      LibraryPreference,
      PrefetchHooks Function()
    >;
typedef $$SeriesOverridesTableCreateCompanionBuilder =
    SeriesOverridesCompanion Function({
      required String bookId,
      required String name,
      required String author,
      Value<int?> volume,
      Value<String?> volumeLabel,
      Value<int> rowid,
    });
typedef $$SeriesOverridesTableUpdateCompanionBuilder =
    SeriesOverridesCompanion Function({
      Value<String> bookId,
      Value<String> name,
      Value<String> author,
      Value<int?> volume,
      Value<String?> volumeLabel,
      Value<int> rowid,
    });

final class $$SeriesOverridesTableReferences
    extends
        BaseReferences<
          _$LibraryDatabase,
          $SeriesOverridesTable,
          SeriesOverride
        > {
  $$SeriesOverridesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $LocalBooksTable _bookIdTable(_$LibraryDatabase db) =>
      db.localBooks.createAlias('series_overrides__book_id__local_books__id');

  $$LocalBooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<String>('book_id')!;

    final manager = $$LocalBooksTableTableManager(
      $_db,
      $_db.localBooks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SeriesOverridesTableFilterComposer
    extends Composer<_$LibraryDatabase, $SeriesOverridesTable> {
  $$SeriesOverridesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get volume => $composableBuilder(
    column: $table.volume,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get volumeLabel => $composableBuilder(
    column: $table.volumeLabel,
    builder: (column) => ColumnFilters(column),
  );

  $$LocalBooksTableFilterComposer get bookId {
    final $$LocalBooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.localBooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalBooksTableFilterComposer(
            $db: $db,
            $table: $db.localBooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SeriesOverridesTableOrderingComposer
    extends Composer<_$LibraryDatabase, $SeriesOverridesTable> {
  $$SeriesOverridesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get volume => $composableBuilder(
    column: $table.volume,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get volumeLabel => $composableBuilder(
    column: $table.volumeLabel,
    builder: (column) => ColumnOrderings(column),
  );

  $$LocalBooksTableOrderingComposer get bookId {
    final $$LocalBooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.localBooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalBooksTableOrderingComposer(
            $db: $db,
            $table: $db.localBooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SeriesOverridesTableAnnotationComposer
    extends Composer<_$LibraryDatabase, $SeriesOverridesTable> {
  $$SeriesOverridesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get author =>
      $composableBuilder(column: $table.author, builder: (column) => column);

  GeneratedColumn<int> get volume =>
      $composableBuilder(column: $table.volume, builder: (column) => column);

  GeneratedColumn<String> get volumeLabel => $composableBuilder(
    column: $table.volumeLabel,
    builder: (column) => column,
  );

  $$LocalBooksTableAnnotationComposer get bookId {
    final $$LocalBooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.localBooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalBooksTableAnnotationComposer(
            $db: $db,
            $table: $db.localBooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SeriesOverridesTableTableManager
    extends
        RootTableManager<
          _$LibraryDatabase,
          $SeriesOverridesTable,
          SeriesOverride,
          $$SeriesOverridesTableFilterComposer,
          $$SeriesOverridesTableOrderingComposer,
          $$SeriesOverridesTableAnnotationComposer,
          $$SeriesOverridesTableCreateCompanionBuilder,
          $$SeriesOverridesTableUpdateCompanionBuilder,
          (SeriesOverride, $$SeriesOverridesTableReferences),
          SeriesOverride,
          PrefetchHooks Function({bool bookId})
        > {
  $$SeriesOverridesTableTableManager(
    _$LibraryDatabase db,
    $SeriesOverridesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SeriesOverridesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SeriesOverridesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SeriesOverridesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> bookId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> author = const Value.absent(),
                Value<int?> volume = const Value.absent(),
                Value<String?> volumeLabel = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SeriesOverridesCompanion(
                bookId: bookId,
                name: name,
                author: author,
                volume: volume,
                volumeLabel: volumeLabel,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String bookId,
                required String name,
                required String author,
                Value<int?> volume = const Value.absent(),
                Value<String?> volumeLabel = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SeriesOverridesCompanion.insert(
                bookId: bookId,
                name: name,
                author: author,
                volume: volume,
                volumeLabel: volumeLabel,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SeriesOverridesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({bookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (bookId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.bookId,
                                referencedTable:
                                    $$SeriesOverridesTableReferences
                                        ._bookIdTable(db),
                                referencedColumn:
                                    $$SeriesOverridesTableReferences
                                        ._bookIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SeriesOverridesTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDatabase,
      $SeriesOverridesTable,
      SeriesOverride,
      $$SeriesOverridesTableFilterComposer,
      $$SeriesOverridesTableOrderingComposer,
      $$SeriesOverridesTableAnnotationComposer,
      $$SeriesOverridesTableCreateCompanionBuilder,
      $$SeriesOverridesTableUpdateCompanionBuilder,
      (SeriesOverride, $$SeriesOverridesTableReferences),
      SeriesOverride,
      PrefetchHooks Function({bool bookId})
    >;

class $LibraryDatabaseManager {
  final _$LibraryDatabase _db;
  $LibraryDatabaseManager(this._db);
  $$LocalBooksTableTableManager get localBooks =>
      $$LocalBooksTableTableManager(_db, _db.localBooks);
  $$LibraryCollectionsTableTableManager get libraryCollections =>
      $$LibraryCollectionsTableTableManager(_db, _db.libraryCollections);
  $$LibraryCollectionBooksTableTableManager get libraryCollectionBooks =>
      $$LibraryCollectionBooksTableTableManager(
        _db,
        _db.libraryCollectionBooks,
      );
  $$LibraryPreferencesTableTableManager get libraryPreferences =>
      $$LibraryPreferencesTableTableManager(_db, _db.libraryPreferences);
  $$SeriesOverridesTableTableManager get seriesOverrides =>
      $$SeriesOverridesTableTableManager(_db, _db.seriesOverrides);
}
