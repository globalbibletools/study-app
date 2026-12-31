import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

part 'gloss_database.g.dart';

@DataClassName('GlossVerseRow')
class GlossVersesTable extends Table {
  TextColumn get wordId => text().named('word_id')();
  IntColumn get textId => integer().named('text').nullable()();
  IntColumn get isAi =>
      integer().named('is_ai').withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {wordId};

  @override
  String get tableName => 'verses';
}

@DataClassName('GlossTextRow')
class GlossTextTable extends Table {
  IntColumn get id => integer().named('_id')();
  TextColumn get glossText => text().named('text')();

  @override
  Set<Column> get primaryKey => {id};

  @override
  String get tableName => 'text';
}

@DriftDatabase(tables: [GlossVersesTable, GlossTextTable])
class GlossDatabase extends _$GlossDatabase {
  GlossDatabase(super.executor);

  factory GlossDatabase.openReadOnly(String path) {
    final database = sqlite3.sqlite3.open(
      path,
      mode: sqlite3.OpenMode.readOnly,
    );
    return GlossDatabase(
      NativeDatabase.opened(database, enableMigrations: false),
    );
  }

  factory GlossDatabase.inMemory() {
    return GlossDatabase(NativeDatabase.memory());
  }

  @override
  int get schemaVersion => 1;
}
