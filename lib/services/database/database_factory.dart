import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Installs the bundled SQLite implementation before any database is opened.
///
/// On mobile and macOS, sqflite's plugin is retained only to resolve the
/// database directory used by earlier releases, so existing databases open in
/// place. Other platforms use an app-private support directory.
Future<void> configureDatabaseFactory() async {
  final String databasesPath;
  if (Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
    databasesPath = await databaseFactorySqflitePlugin.getDatabasesPath();
  } else {
    databasesPath = (await getApplicationSupportDirectory()).path;
  }

  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  await databaseFactory.setDatabasesPath(databasesPath);
}
