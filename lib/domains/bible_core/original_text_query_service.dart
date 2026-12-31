import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/original_text_database.dart';
import 'package:gbt/domains/bible_core/word.dart';
import 'package:gbt/services/logging/log.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

class OriginalTextQueryService {
  static const _databaseName = 'hebrew_greek.db';
  static const _databaseVersion = HebrewGreekSchema.databaseVersion;
  Future<OriginalTextDatabase>? _database;

  Future<OriginalTextDatabase> _getDatabase() => _database ??= _openDatabase();

  Future<OriginalTextDatabase> _openDatabase() async {
    final databasesPath = (await getApplicationSupportDirectory()).path;
    final path = join(databasesPath, _databaseName);
    final exists = await File(path).exists();

    if (!exists) {
      info('Creating new copy of $_databaseName from assets');
      await _copyDatabaseFromAssets(path);
    } else {
      final currentVersion = _getDatabaseVersion(path);
      if (currentVersion != _databaseVersion) {
        info(
          'Updating Hebrew/Greek database from version $currentVersion to $_databaseVersion',
        );
        await File(path).delete();
        await _copyDatabaseFromAssets(path);
      } else {
        info("Opening existing $_databaseName database");
      }
    }
    return OriginalTextDatabase.open(path);
  }

  int _getDatabaseVersion(String path) {
    final database = sqlite3.sqlite3.open(path);
    try {
      return database.userVersion;
    } finally {
      database.close();
    }
  }

  Future<void> _copyDatabaseFromAssets(String path) async {
    await Directory(dirname(path)).create(recursive: true);
    final data = await rootBundle.load(join('assets/databases', _databaseName));
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    await File(path).writeAsBytes(bytes, flush: true);
  }

  static String _formatVerseId(int bookId, int chapter, [int? verse]) {
    final book = bookId.toString().padLeft(2, '0');
    final chapterStr = chapter.toString().padLeft(3, '0');
    if (verse == null) {
      return '$book$chapterStr';
    }
    return '$book$chapterStr${verse.toString().padLeft(3, '0')}';
  }

  Future<List<HebrewGreekWord>> getChapter(int bookId, int chapter) async {
    final database = await _getDatabase();
    final words = database.originalWordsTable;
    final verses = database.originalVersesTable;
    final text = database.originalTextTable;
    final verseIdPrefix = _formatVerseId(bookId, chapter);

    final query =
        database.select(words).join([
            innerJoin(verses, words.verseId.equalsExp(verses.verseId)),
            innerJoin(text, words.textId.equalsExp(text.id)),
          ])
          ..where(
            words.verseId.isBiggerOrEqualValue('${verseIdPrefix}000') &
                words.verseId.isSmallerOrEqualValue('${verseIdPrefix}999'),
          )
          ..orderBy([OrderingTerm.asc(words.wordId)]);

    final rows = await query.get();
    return rows.map((row) {
      return _toHebrewGreekWord(
        word: row.readTable(words),
        verse: row.readTable(verses),
        text: row.readTable(text),
      );
    }).toList();
  }

  Future<HebrewGreekWord?> getWordForId(String wordId) async {
    final database = await _getDatabase();
    final words = database.originalWordsTable;
    final verses = database.originalVersesTable;
    final text = database.originalTextTable;

    final query = database.select(words).join([
      innerJoin(verses, words.verseId.equalsExp(verses.verseId)),
      innerJoin(text, words.textId.equalsExp(text.id)),
    ])..where(words.wordId.equals(wordId));

    final rows = await query.get();
    if (rows.isEmpty) return null;
    final row = rows.first;
    return _toHebrewGreekWord(
      word: row.readTable(words),
      verse: row.readTable(verses),
      text: row.readTable(text),
    );
  }

  HebrewGreekWord _toHebrewGreekWord({
    required OriginalWordRow word,
    required OriginalVerseRow verse,
    required OriginalTextRow text,
    String? strongsCode,
  }) {
    return HebrewGreekWord(
      id: word.wordId,
      reference: Reference(
        bookId: verse.book,
        chapter: verse.chapter,
        verse: verse.verse,
      ),
      text: text.textValue,
      strongsCode: strongsCode,
    );
  }

  Future<(String, String)?> getStrongsAndGrammar(String wordId) async {
    final database = await _getDatabase();
    final words = database.originalWordsTable;
    final strongs = database.originalStrongsTable;
    final grammar = database.originalGrammarTable;

    final query = database.select(words).join([
      innerJoin(strongs, words.strongs.equalsExp(strongs.id)),
      innerJoin(grammar, words.grammar.equalsExp(grammar.id)),
    ])..where(words.wordId.equals(wordId));

    final result = await query.get();
    if (result.isEmpty) return null;

    final row = result.first;
    return (row.readTable(strongs).code, row.readTable(grammar).grammarText);
  }

  Future<List<Reference>> allVersesForStrongsCode(String strongsCode) async {
    final database = await _getDatabase();
    final verses = database.originalVersesTable;
    final words = database.originalWordsTable;
    final strongs = database.originalStrongsTable;

    final query =
        database.select(verses, distinct: true).join([
            innerJoin(
              words,
              words.verseId.equalsExp(verses.verseId),
              useColumns: false,
            ),
            innerJoin(
              strongs,
              words.strongs.equalsExp(strongs.id),
              useColumns: false,
            ),
          ])
          ..where(strongs.code.equals(strongsCode))
          ..orderBy([
            OrderingTerm.asc(verses.book),
            OrderingTerm.asc(verses.chapter),
            OrderingTerm.asc(verses.verse),
          ]);

    final rows = await query.get();
    return rows.map((row) => _toReference(row.readTable(verses))).toList();
  }

  Future<int> countVersesForStrongsCode(String strongsCode) async {
    final database = await _getDatabase();
    final verses = database.originalVersesTable;
    final words = database.originalWordsTable;
    final strongs = database.originalStrongsTable;
    final count = verses.verseId.count(distinct: true);

    final query = database.selectOnly(verses)
      ..addColumns([count])
      ..join([
        innerJoin(words, words.verseId.equalsExp(verses.verseId)),
        innerJoin(strongs, words.strongs.equalsExp(strongs.id)),
      ])
      ..where(strongs.code.equals(strongsCode));

    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Future<List<Reference>> versesForStrongsCodePage(
    String strongsCode, {
    required int offset,
    required int limit,
  }) async {
    final database = await _getDatabase();
    final verses = database.originalVersesTable;
    final words = database.originalWordsTable;
    final strongs = database.originalStrongsTable;

    final query =
        database.select(verses, distinct: true).join([
            innerJoin(
              words,
              words.verseId.equalsExp(verses.verseId),
              useColumns: false,
            ),
            innerJoin(
              strongs,
              words.strongs.equalsExp(strongs.id),
              useColumns: false,
            ),
          ])
          ..where(strongs.code.equals(strongsCode))
          ..orderBy([
            OrderingTerm.asc(verses.book),
            OrderingTerm.asc(verses.chapter),
            OrderingTerm.asc(verses.verse),
          ])
          ..limit(limit, offset: offset);

    final rows = await query.get();
    return rows.map((row) => _toReference(row.readTable(verses))).toList();
  }

  Reference _toReference(OriginalVerseRow verse) {
    return Reference(
      bookId: verse.book,
      chapter: verse.chapter,
      verse: verse.verse,
    );
  }

  Future<String?> strongsCodeRoot(String strongsCode) async {
    final database = await _getDatabase();
    final strongs = database.originalStrongsTable;

    final query = database.selectOnly(strongs)
      ..addColumns([strongs.root])
      ..where(strongs.code.equals(strongsCode))
      ..limit(1);

    final row = await query.getSingleOrNull();
    return row?.read(strongs.root);
  }

  Future<List<HebrewGreekWord>> wordsForVerse(
    Reference reference, {
    bool includeStrongs = false,
  }) async {
    final database = await _getDatabase();
    final words = database.originalWordsTable;
    final verses = database.originalVersesTable;
    final text = database.originalTextTable;
    final strongs = database.originalStrongsTable;

    final joins = [
      innerJoin(verses, words.verseId.equalsExp(verses.verseId)),
      innerJoin(text, words.textId.equalsExp(text.id)),
      if (includeStrongs)
        innerJoin(strongs, words.strongs.equalsExp(strongs.id)),
    ];
    final query = database.select(words).join(joins)
      ..where(
        words.verseId.equals(
          _formatVerseId(reference.bookId, reference.chapter, reference.verse),
        ),
      )
      ..orderBy([OrderingTerm.asc(words.wordId)]);

    final rows = await query.get();
    return rows.map((row) {
      return _toHebrewGreekWord(
        word: row.readTable(words),
        verse: row.readTable(verses),
        text: row.readTable(text),
        strongsCode: includeStrongs ? row.readTable(strongs).code : null,
      );
    }).toList();
  }

  /// Queries the database for unique normalized words starting with a given prefix,
  /// ordered by frequency (most frequent first).
  ///
  /// - [prefix]: The search prefix. Diacritics, punctuation, and case will be ignored.
  Future<List<String>> getWordsStartingWith(String prefix, {int? limit}) async {
    if (prefix.isEmpty) {
      return [];
    }

    final String normalizedPrefix = normalizeHebrewGreek(prefix);

    if (normalizedPrefix.isEmpty) {
      return [];
    }

    final database = await _getDatabase();
    final text = database.originalTextTable;
    final query = database.selectOnly(text, distinct: true)
      ..addColumns([text.normalized])
      ..where(text.normalized.like('$normalizedPrefix%'))
      ..orderBy([OrderingTerm.asc(text.id)]);
    if (limit != null && limit > 0) {
      query.limit(limit);
    }

    final rows = await query.get();
    return rows.map((row) => row.read(text.normalized)!).toList();
  }

  /// Searches for verses containing one or more normalized words.
  ///
  /// If more than one word is provided, it returns verses that contain ALL of them.
  ///
  /// Returns a list of `Reference` objects for each matching verse.
  Future<List<Reference>> searchVersesByNormalizedWords(
    List<String> normalizedWords,
  ) async {
    if (normalizedWords.isEmpty) {
      return [];
    }

    final database = await _getDatabase();
    final uniqueWords = normalizedWords.toSet().toList();
    final verses = database.originalVersesTable;
    final words = database.originalWordsTable;
    final text = database.originalTextTable;

    final query = database.selectOnly(verses)
      ..addColumns([verses.book, verses.chapter, verses.verse])
      ..join([
        innerJoin(words, words.verseId.equalsExp(verses.verseId)),
        innerJoin(text, words.textId.equalsExp(text.id)),
      ])
      ..where(text.normalized.isIn(uniqueWords))
      ..groupBy(
        [verses.verseId],
        having: text.normalized
            .count(distinct: true)
            .equals(uniqueWords.length),
      )
      ..orderBy([
        OrderingTerm.asc(verses.book),
        OrderingTerm.asc(verses.chapter),
        OrderingTerm.asc(verses.verse),
      ]);

    final rows = await query.get();
    return rows.map(_referenceFromRow(verses)).toList();
  }

  Future<int> countSearchVersesByNormalizedWords(
    List<String> normalizedWords,
  ) async {
    if (normalizedWords.isEmpty) return 0;
    final database = await _getDatabase();
    final uniqueWords = normalizedWords.toSet().toList();
    final verses = database.originalVersesTable;
    final words = database.originalWordsTable;
    final text = database.originalTextTable;

    final query = database.selectOnly(verses)
      ..addColumns([verses.verseId])
      ..join([
        innerJoin(words, words.verseId.equalsExp(verses.verseId)),
        innerJoin(text, words.textId.equalsExp(text.id)),
      ])
      ..where(text.normalized.isIn(uniqueWords))
      ..groupBy(
        [verses.verseId],
        having: text.normalized
            .count(distinct: true)
            .equals(uniqueWords.length),
      );

    final rows = await query.get();
    return rows.length;
  }

  Future<List<Reference>> searchVersesByNormalizedWordsPage(
    List<String> normalizedWords, {
    required int offset,
    required int limit,
  }) async {
    if (normalizedWords.isEmpty) return [];
    final database = await _getDatabase();
    final uniqueWords = normalizedWords.toSet().toList();
    final verses = database.originalVersesTable;
    final words = database.originalWordsTable;
    final text = database.originalTextTable;

    final query = database.selectOnly(verses)
      ..addColumns([verses.book, verses.chapter, verses.verse])
      ..join([
        innerJoin(words, words.verseId.equalsExp(verses.verseId)),
        innerJoin(text, words.textId.equalsExp(text.id)),
      ])
      ..where(text.normalized.isIn(uniqueWords))
      ..groupBy(
        [verses.verseId],
        having: text.normalized
            .count(distinct: true)
            .equals(uniqueWords.length),
      )
      ..orderBy([
        OrderingTerm.asc(verses.book),
        OrderingTerm.asc(verses.chapter),
        OrderingTerm.asc(verses.verse),
      ])
      ..limit(limit, offset: offset);

    final rows = await query.get();
    return rows.map(_referenceFromRow(verses)).toList();
  }

  /// Searches for all instances of a word, ignoring punctuation and capitalization.
  ///
  /// Returns a list of unique [Reference]s for the verses that contain a match.
  Future<List<Reference>> searchExactMatchNoPunctuation(String query) async {
    query = removePunctuation(query);

    if (query.isEmpty) {
      return [];
    }

    final database = await _getDatabase();
    final verses = database.originalVersesTable;
    final words = database.originalWordsTable;
    final text = database.originalTextTable;

    final rows =
        await (database.select(verses, distinct: true).join([
                innerJoin(
                  words,
                  words.verseId.equalsExp(verses.verseId),
                  useColumns: false,
                ),
                innerJoin(
                  text,
                  words.textId.equalsExp(text.id),
                  useColumns: false,
                ),
              ])
              ..where(text.noPunctuation.equals(query))
              ..orderBy([
                OrderingTerm.asc(verses.book),
                OrderingTerm.asc(verses.chapter),
                OrderingTerm.asc(verses.verse),
              ]))
            .get();

    return rows.map((row) => _toReference(row.readTable(verses))).toList();
  }

  Future<int> countSearchExactMatchNoPunctuation(String query) async {
    query = removePunctuation(query);
    if (query.isEmpty) return 0;
    final database = await _getDatabase();
    final verses = database.originalVersesTable;
    final words = database.originalWordsTable;
    final text = database.originalTextTable;
    final count = verses.verseId.count(distinct: true);

    final queryBuilder = database.selectOnly(verses)
      ..addColumns([count])
      ..join([
        innerJoin(words, words.verseId.equalsExp(verses.verseId)),
        innerJoin(text, words.textId.equalsExp(text.id)),
      ])
      ..where(text.noPunctuation.equals(query));

    final row = await queryBuilder.getSingle();
    return row.read(count) ?? 0;
  }

  Future<List<Reference>> searchExactMatchNoPunctuationPage(
    String query, {
    required int offset,
    required int limit,
  }) async {
    query = removePunctuation(query);
    if (query.isEmpty) return [];
    final database = await _getDatabase();
    final verses = database.originalVersesTable;
    final words = database.originalWordsTable;
    final text = database.originalTextTable;

    final rows =
        await (database.select(verses, distinct: true).join([
                innerJoin(
                  words,
                  words.verseId.equalsExp(verses.verseId),
                  useColumns: false,
                ),
                innerJoin(
                  text,
                  words.textId.equalsExp(text.id),
                  useColumns: false,
                ),
              ])
              ..where(text.noPunctuation.equals(query))
              ..orderBy([
                OrderingTerm.asc(verses.book),
                OrderingTerm.asc(verses.chapter),
                OrderingTerm.asc(verses.verse),
              ])
              ..limit(limit, offset: offset))
            .get();

    return rows.map((row) => _toReference(row.readTable(verses))).toList();
  }

  Future<Map<(int, int), int>> getVersification() async {
    final database = await _getDatabase();
    final verses = database.originalVersesTable;
    final count = countAll();

    final query = database.selectOnly(verses)
      ..addColumns([verses.book, verses.chapter, count])
      ..groupBy([verses.book, verses.chapter]);

    final rows = await query.get();
    return {
      for (final row in rows)
        (row.read(verses.book)!, row.read(verses.chapter)!): row.read(count)!,
    };
  }

  Future<Map<(int, int), List<int>>> getVerseInventory({
    required Set<int> bookIds,
  }) async {
    if (bookIds.isEmpty) return {};
    final database = await _getDatabase();
    final verses = database.originalVersesTable;

    final query = database.selectOnly(verses)
      ..addColumns([verses.book, verses.chapter, verses.verse])
      ..where(verses.book.isIn(bookIds))
      ..orderBy([
        OrderingTerm.asc(verses.book),
        OrderingTerm.asc(verses.chapter),
        OrderingTerm.asc(verses.verse),
      ]);

    final rows = await query.get();
    final inventory = <(int, int), List<int>>{};
    for (final row in rows) {
      final key = (row.read(verses.book)!, row.read(verses.chapter)!);
      (inventory[key] ??= <int>[]).add(row.read(verses.verse)!);
    }
    return inventory;
  }

  Reference Function(TypedResult) _referenceFromRow(
    OriginalVersesTable verses,
  ) {
    return (row) => Reference(
      bookId: row.read(verses.book)!,
      chapter: row.read(verses.chapter)!,
      verse: row.read(verses.verse)!,
    );
  }
}
