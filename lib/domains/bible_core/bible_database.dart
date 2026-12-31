import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

part 'bible_database.g.dart';

@DataClassName('BibleVerseRow')
class BibleTextTable extends Table {
  IntColumn get id => integer().autoIncrement().named('_id')();
  IntColumn get reference => integer().named('reference')();
  TextColumn get verseText => text().named('text')();
  TextColumn get format => text().named('format')();

  @override
  String get tableName => 'bible';
}

@DriftDatabase(tables: [BibleTextTable])
class BibleDatabase extends _$BibleDatabase {
  BibleDatabase(super.executor);

  factory BibleDatabase.openReadOnly(String path) {
    final database = sqlite3.sqlite3.open(
      path,
      mode: sqlite3.OpenMode.readOnly,
    );
    return BibleDatabase(
      NativeDatabase.opened(database, enableMigrations: false),
    );
  }

  factory BibleDatabase.inMemory() {
    return BibleDatabase(NativeDatabase.memory());
  }

  @override
  int get schemaVersion => 1;
}
