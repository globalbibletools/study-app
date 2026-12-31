import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

part 'original_text_database.g.dart';

@DataClassName('OriginalVerseRow')
class OriginalVersesTable extends Table {
  TextColumn get verseId => text().named('verse_id')();
  IntColumn get book => integer().named('book')();
  IntColumn get chapter => integer().named('chapter')();
  IntColumn get verse => integer().named('verse')();

  @override
  Set<Column> get primaryKey => {verseId};

  @override
  String get tableName => 'verses';
}

@DataClassName('OriginalWordRow')
class OriginalWordsTable extends Table {
  TextColumn get wordId => text().named('word_id')();
  TextColumn get verseId =>
      text().named('verse_id').references(OriginalVersesTable, #verseId)();
  IntColumn get textId => integer().named('text')();
  IntColumn get grammar => integer().named('grammar')();
  IntColumn get strongs => integer().named('strongs')();

  @override
  Set<Column> get primaryKey => {wordId};

  @override
  String get tableName => 'words';
}

@DataClassName('OriginalTextRow')
class OriginalTextTable extends Table {
  IntColumn get id => integer().named('_id')();
  TextColumn get textValue => text().named('text')();
  TextColumn get noPunctuation => text().named('no_punctuation')();
  TextColumn get normalized => text().named('normalized')();

  @override
  Set<Column> get primaryKey => {id};

  @override
  String get tableName => 'text';
}

@DataClassName('OriginalGrammarRow')
class OriginalGrammarTable extends Table {
  IntColumn get id => integer().named('_id')();
  TextColumn get grammarText => text().named('grammar')();

  @override
  Set<Column> get primaryKey => {id};

  @override
  String get tableName => 'grammar';
}

@DataClassName('OriginalStrongsRow')
class OriginalStrongsTable extends Table {
  IntColumn get id => integer().named('_id')();
  TextColumn get code => text().named('code')();
  TextColumn get root => text().named('root').nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  String get tableName => 'strongs';
}

@DriftDatabase(
  tables: [
    OriginalVersesTable,
    OriginalWordsTable,
    OriginalTextTable,
    OriginalGrammarTable,
    OriginalStrongsTable,
  ],
)
class OriginalTextDatabase extends _$OriginalTextDatabase {
  OriginalTextDatabase(super.executor);

  factory OriginalTextDatabase.open(String path) {
    return OriginalTextDatabase(NativeDatabase(File(path)));
  }

  factory OriginalTextDatabase.inMemory() {
    return OriginalTextDatabase(NativeDatabase.memory());
  }

  @override
  int get schemaVersion => HebrewGreekSchema.databaseVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_words_verse_id '
        'ON ${HebrewGreekSchema.wordsTable} '
        '(${HebrewGreekSchema.wordsColVerseId})',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_words_strongs '
        'ON ${HebrewGreekSchema.wordsTable} '
        '(${HebrewGreekSchema.wordsColStrongs})',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_words_text '
        'ON ${HebrewGreekSchema.wordsTable} '
        '(${HebrewGreekSchema.wordsColText})',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_strongs_code '
        'ON ${HebrewGreekSchema.strongsTable} '
        '(${HebrewGreekSchema.strongsColCode})',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_normalized '
        'ON ${HebrewGreekSchema.textTable} '
        '(${HebrewGreekSchema.textColNormalized})',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_no_punctuation '
        'ON ${HebrewGreekSchema.textTable} '
        '(${HebrewGreekSchema.textColNoPunctuation})',
      );
    },
  );
}
