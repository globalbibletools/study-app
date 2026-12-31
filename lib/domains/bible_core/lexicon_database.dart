import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

part 'lexicon_database.g.dart';

@DataClassName('LexiconStrongsRow')
class LexiconStrongsTable extends Table {
  TextColumn get strongsCode => text().named('strongs_code')();
  IntColumn get lemmaId => integer().named('lemma_id')();

  @override
  Set<Column> get primaryKey => {strongsCode, lemmaId};

  @override
  String get tableName => 'strongs';
}

@DataClassName('LexiconGrammarRow')
class LexiconGrammarTable extends Table {
  IntColumn get id => integer().named('_id')();
  TextColumn get grammarText => text().named('text').unique()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  String get tableName => 'grammar';
}

@DataClassName('LexiconMeaningRow')
class LexiconMeaningsTable extends Table {
  IntColumn get lexId => integer().named('lex_id')();
  IntColumn get grammarId => integer()
      .named('grammar_id')
      .nullable()
      .references(LexiconGrammarTable, #id)();
  TextColumn get lemma => text().named('Lemma')();
  TextColumn get definitionShort =>
      text().named('definition_short').nullable()();
  TextColumn get comments => text().named('comments').nullable()();
  TextColumn get glosses => text().named('glosses')();

  @override
  Set<Column> get primaryKey => {lexId};

  @override
  String get tableName => 'meanings';
}

@DriftDatabase(
  tables: [LexiconStrongsTable, LexiconGrammarTable, LexiconMeaningsTable],
)
class LexiconDatabase extends _$LexiconDatabase {
  LexiconDatabase(super.executor);

  factory LexiconDatabase.open(String path) {
    return LexiconDatabase(NativeDatabase(File(path)));
  }

  factory LexiconDatabase.inMemory() {
    return LexiconDatabase(NativeDatabase.memory());
  }

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_strongs_code '
        'ON ${LexiconSchema.strongsTable} '
        '(${LexiconSchema.strongsColStrongs})',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_meanings_derived_lemma_id '
        'ON ${LexiconSchema.meaningsTable} '
        '(${LexiconSchema.meaningsColLexId} / ${LexiconSchema.lemmaIdOffset})',
      );
    },
  );
}
