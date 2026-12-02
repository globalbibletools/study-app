import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
