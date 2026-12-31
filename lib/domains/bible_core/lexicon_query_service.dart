import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:flutter/services.dart';
import 'package:gbt/domains/bible_core/lexicon_meaning.dart';
import 'package:gbt/services/logging/log.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

export 'package:gbt/domains/bible_core/lexicon_meaning.dart';

class LexiconQueryService {
  static const _hebrewDatabaseName = 'sdbh.db';
  static const _greekDatabaseName = 'sdbg.db';
  static const _hebrewDbVersion = 2;
  static const _greekDbVersion = 2;

  Future<Database>? _hebrewDatabase;
  Future<Database>? _greekDatabase;

  Future<Database> _getDatabase(String strongsCode) {
    if (strongsCode.startsWith('H')) {
      return _hebrewDatabase ??= _openDatabase(
        _hebrewDatabaseName,
        _hebrewDbVersion,
      );
    }
    return _greekDatabase ??= _openDatabase(
      _greekDatabaseName,
      _greekDbVersion,
    );
  }

  Future<Database> _openDatabase(
    String databaseName,
    int databaseVersion,
  ) async {
    var databasesPath = await getDatabasesPath();
    var path = join(databasesPath, databaseName);
    var exists = await databaseExists(path);

    if (!exists) {
      info('Creating new copy of $databaseName from assets');
      await _copyDatabaseFromAssets(path, databaseName);
    } else {
      var currentVersion = await _getDatabaseVersion(path);
      if (currentVersion != databaseVersion) {
        info(
          'Updating Hebrew/Greek database from version $currentVersion to $databaseVersion',
        );
        await deleteDatabase(path);
        await _copyDatabaseFromAssets(path, databaseName);
      } else {
        info("Opening existing $databaseName database");
      }
    }
    return openDatabase(path, version: databaseVersion);
  }

  Future<int> _getDatabaseVersion(String path) async {
    var db = await openDatabase(path);
    var version = await db.getVersion();
    await db.close();
    return version;
  }

  Future<void> _copyDatabaseFromAssets(String path, String name) async {
    await Directory(dirname(path)).create(recursive: true);
    final data = await rootBundle.load(join('assets/databases', name));
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    await File(path).writeAsBytes(bytes, flush: true);
  }

  /// Retrieves all the meanings for a given Strong's code.
  ///
  /// The [strongsCode] should start with 'H' for Hebrew or 'G' for Greek.
  /// This method queries the appropriate database and returns a list of all
  /// matching meaning entries.
  Future<List<LexiconMeaning>> getMeaningsForStrongs(String strongsCode) async {
    final db = await _getDatabase(strongsCode);
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      LexiconSchema.getMeaningsForStrongsQuery,
      [strongsCode],
    );

    return maps.map((map) => LexiconMeaning.fromMap(map)).toList();
  }
}
