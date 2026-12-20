import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import 'data/library_database.dart';
import 'data/library_repository.dart';
import 'library_model.dart';
import 'library_text.dart';
import 'screens/library_shelf.dart';

/// A self-contained EPUB library. Mount once beneath a MaterialApp.
///
/// The shelf owns navigation within the library. The host owns its root route.
class LibraryRoot extends StatefulWidget {
  const LibraryRoot({super.key});
  @override
  State<LibraryRoot> createState() => _LibraryRootState();
}

class _LibraryRootState extends State<LibraryRoot> {
  final _navigator = GlobalKey<NavigatorState>();
  LibraryDatabase? _database;
  LibraryModel? _model;
  Object? _error;
  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    LibraryDatabase? database;
    LibraryModel? model;
    try {
      final support = await getApplicationSupportDirectory();
      final directory = await Directory(
        p.join(support.path, 'library'),
      ).create(recursive: true);
      database = LibraryDatabase.open(
        File(p.join(support.path, 'library.sqlite')),
      );
      model = LibraryModel(LibraryRepository(database, directory));
      await model.initialize();
      if (!mounted) {
        model.dispose();
        await database.close();
        return;
      }
      setState(() {
        _database = database;
        _model = model;
        _error = null;
      });
    } catch (error) {
      model?.dispose();
      await database?.close();
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  void dispose() {
    _model?.dispose();
    if (_database != null) unawaited(_database!.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_model == null) {
      return Scaffold(
        appBar: AppBar(title: Text(libraryText(context, 'Library', '書庫'))),
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      libraryText(context, 'Unable to open library', '無法開啟書庫'),
                    ),
                    Text('$_error'),
                    TextButton(
                      onPressed: () {
                        setState(() => _error = null);
                        unawaited(_open());
                      },
                      child: Text(libraryText(context, 'Retry', '重試')),
                    ),
                  ],
                ),
        ),
      );
    }
    return ChangeNotifierProvider.value(
      value: _model!,
      child: NavigatorPopHandler<void>(
        onPopWithResult: (_) => _navigator.currentState?.maybePop(),
        child: Navigator(
          key: _navigator,
          onGenerateRoute: (_) =>
              MaterialPageRoute<void>(builder: (_) => const LibraryShelf()),
        ),
      ),
    );
  }
}
