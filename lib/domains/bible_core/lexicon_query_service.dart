import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'package:gbt/domains/bible_core/lexicon_database.dart';
import 'package:gbt/domains/bible_core/lexicon_meaning.dart';
import 'package:gbt/services/logging/log.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

export 'package:gbt/domains/bible_core/lexicon_meaning.dart';

class LexiconQueryService {
  static const _hebrewDatabaseName = 'sdbh.db';
  static const _greekDatabaseName = 'sdbg.db';
  static const _hebrewDbVersion = 2;
  static const _greekDbVersion = 2;

  Future<LexiconDatabase>? _hebrewDatabase;
  Future<LexiconDatabase>? _greekDatabase;

  Future<LexiconDatabase> _getDatabase(String strongsCode) {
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

  Future<LexiconDatabase> _openDatabase(
    String databaseName,
    int databaseVersion,
  ) async {
    final databasesPath = (await getApplicationSupportDirectory()).path;
    final path = join(databasesPath, databaseName);
    final exists = await File(path).exists();

    if (!exists) {
      info('Creating new copy of $databaseName from assets');
      await _copyDatabaseFromAssets(path, databaseName);
    } else {
      final currentVersion = _getDatabaseVersion(path);
      if (currentVersion != databaseVersion) {
        info(
          'Updating Hebrew/Greek database from version $currentVersion to $databaseVersion',
        );
        await File(path).delete();
        await _copyDatabaseFromAssets(path, databaseName);
      } else {
        info("Opening existing $databaseName database");
      }
    }
    return LexiconDatabase.open(path);
  }

  int _getDatabaseVersion(String path) {
    final database = sqlite3.sqlite3.open(path);
    try {
      return database.userVersion;
    } finally {
      database.close();
    }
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
    final database = await _getDatabase(strongsCode);
    final meanings = database.lexiconMeaningsTable;
    final grammar = database.lexiconGrammarTable;
    final strongs = database.lexiconStrongsTable;

    final query = database.select(meanings).join([
      innerJoin(
        strongs,
        (meanings.lexId / Variable<int>(LexiconSchema.lemmaIdOffset)).equalsExp(
          strongs.lemmaId,
        ),
      ),
      leftOuterJoin(grammar, meanings.grammarId.equalsExp(grammar.id)),
    ])..where(strongs.strongsCode.equals(strongsCode));

    final rows = await query.get();
    return rows.map((row) {
      final meaning = row.readTable(meanings);
      return LexiconMeaning.fromMap({
        LexiconSchema.meaningsColLexId: meaning.lexId,
        LexiconSchema.meaningsColLemma: meaning.lemma,
        LexiconSchema.meaningsColDefinitionShort: meaning.definitionShort,
        LexiconSchema.meaningsColComments: meaning.comments,
        LexiconSchema.meaningsColGlosses: meaning.glosses,
        LexiconSchema.grammarColText: row.readTableOrNull(grammar)?.grammarText,
      });
    }).toList();
  }
}
