import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;
import 'package:gbt/domains/reading_plans/model.dart' show GoalType;
import 'package:gbt/domains/reading_plans/reading_plan_unit_of_work.dart';
import 'package:gbt/domains/reading_plans/verse_state_repository.dart';
import 'package:gbt/services/logging/log.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' show getDatabasesPath;

part 'reading_plan_database.g.dart';

typedef LegacyDailyGoalProvider = String? Function();

@DataClassName('ReadingPlanRow')
class ReadingPlanTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get planName => text().named('plan_name')();
  TextColumn get createdAt => text().named('created_at')();
  TextColumn get goalType => text().named('goal_type').nullable()();
  IntColumn get goalValue => integer().named('goal_value')();
  IntColumn get isBookmarked => integer().named('is_bookmarked')();

  @override
  String get tableName => 'reading_plan';
}

@DataClassName('ReadingPlanBookRow')
class ReadingPlanBookTable extends Table {
  IntColumn get readingPlanId => integer().named('reading_plan_id')();
  IntColumn get bookId => integer().named('book_id')();
  IntColumn get ord => integer()();

  @override
  Set<Column> get primaryKey => {readingPlanId, bookId};

  @override
  String get tableName => 'reading_plan_book';
}

@DataClassName('ReadingSessionRow')
class ReadingSessionTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get rsDate => text().named('rs_date')();
  TextColumn get startTime => text().named('start_time')();
  TextColumn get endTime => text().named('end_time').nullable()();
  IntColumn get readSeconds =>
      integer().named('read_seconds').withDefault(const Constant(0))();
  IntColumn get verses => integer()();
  IntColumn get readingPlanId => integer().named('reading_plan_id')();
  IntColumn get isManual =>
      integer().named('is_manual').withDefault(const Constant(0))();

  @override
  String get tableName => 'rs_session';
}

@DataClassName('SessionLogRow')
class SessionLogTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get rsSessionId => integer().named('rs_session_id')();
  IntColumn get bookId => integer().named('book_id')();
  IntColumn get chapter => integer()();
  IntColumn get verse => integer()();
  TextColumn get timestamp => text().named('date_time')();
  IntColumn get readingPlanId => integer().named('reading_plan_id')();

  @override
  String get tableName => 'rs_log';
}

@DataClassName('VerseStateRow')
@TableIndex(
  name: 'idx_rs_verse_state_plan_book',
  columns: {#readingPlanId, #bookId},
)
class VerseStateTable extends Table {
  IntColumn get readingPlanId => integer().named('reading_plan_id')();
  IntColumn get bookId => integer().named('book_id')();
  IntColumn get chapter => integer()();
  IntColumn get verse => integer()();
  IntColumn get readCount =>
      integer().named('read_count').withDefault(const Constant(0))();
  TextColumn get lastRead => text().named('last_read').nullable()();

  @override
  Set<Column> get primaryKey => {readingPlanId, bookId, chapter, verse};

  @override
  String get tableName => 'rs_verse_state';
}

@DataClassName('DaySummaryRow')
class DaySummaryTable extends Table {
  IntColumn get readingPlanId => integer().named('reading_plan_id')();
  TextColumn get rsDate => text().named('rs_date')();
  IntColumn get rsSeconds => integer().named('rs_seconds')();
  IntColumn get rsVerses => integer().named('rs_verses')();
  TextColumn get goalType => text().named('goal_type').nullable()();
  IntColumn get goalValue => integer().named('goal_value').nullable()();
  IntColumn get goalReached =>
      integer().named('goal_reached').withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {readingPlanId, rsDate};

  @override
  String get tableName => 'rs_day_summary';
}

@DriftDatabase(
  tables: [
    ReadingPlanTable,
    ReadingPlanBookTable,
    ReadingSessionTable,
    SessionLogTable,
    VerseStateTable,
    DaySummaryTable,
  ],
)
class ReadingPlanDatabase extends _$ReadingPlanDatabase {
  factory ReadingPlanDatabase({
    required VerseInventoryProvider verseInventoryProvider,
    required LegacyDailyGoalProvider legacyDailyGoal,
  }) {
    return ReadingPlanDatabase._(
      LazyDatabase(() async {
        final path = p.join(await getDatabasesPath(), _defaultDatabaseName);
        return NativeDatabase(File(path));
      }),
      verseInventoryProvider: verseInventoryProvider,
      legacyDailyGoal: legacyDailyGoal,
    );
  }

  factory ReadingPlanDatabase.atPath(
    String path, {
    required VerseInventoryProvider verseInventoryProvider,
    required LegacyDailyGoalProvider legacyDailyGoal,
  }) {
    return ReadingPlanDatabase._(
      NativeDatabase(File(path)),
      verseInventoryProvider: verseInventoryProvider,
      legacyDailyGoal: legacyDailyGoal,
    );
  }

  @visibleForTesting
  factory ReadingPlanDatabase.inMemory({
    required VerseInventoryProvider verseInventoryProvider,
    required LegacyDailyGoalProvider legacyDailyGoal,
  }) {
    return ReadingPlanDatabase._(
      NativeDatabase.memory(),
      verseInventoryProvider: verseInventoryProvider,
      legacyDailyGoal: legacyDailyGoal,
    );
  }

  ReadingPlanDatabase._(
    super.executor, {
    required VerseInventoryProvider verseInventoryProvider,
    required LegacyDailyGoalProvider legacyDailyGoal,
  }) : _verseInventoryProvider = verseInventoryProvider,
       _legacyDailyGoal = legacyDailyGoal;

  static const _defaultDatabaseName = 'reading_session.db';

  final VerseInventoryProvider _verseInventoryProvider;
  final LegacyDailyGoalProvider _legacyDailyGoal;

  Future<void>? _initFuture;

  VerseInventoryProvider get verseInventoryProvider => _verseInventoryProvider;

  Future<void> init() async {
    if (_initFuture != null) {
      return _initFuture;
    }

    _initFuture = _init();
    try {
      await _initFuture;
    } catch (err, stackTrace) {
      _initFuture = null;
      error(
        'Failed to initialize reading session database',
        error: err,
        stackTrace: stackTrace,
      );
      rethrow;
    }
    return _initFuture;
  }

  Future<void> _init() async {
    await customSelect('SELECT 1').get();
  }

  Future<T> unitOfWork<T>(
    Future<T> Function(ReadingPlanUnitOfWork uow) action,
  ) {
    return ReadingPlanUnitOfWork.run(this, action);
  }

  /// Sessions for a plan on a local day, ordered by start time then id. The
  /// `date(rs_date)` predicate stays raw SQL because legacy rows may carry
  /// time-of-day components, and every repository and query needing the
  /// day's sessions goes through this one helper.
  Future<List<ReadingSessionRow>> sessionsForDay(
    int readingPlanId,
    DateTime day,
  ) {
    return customSelect(
      'SELECT * FROM rs_session '
      'WHERE date(rs_date) = date(?) AND reading_plan_id = ? '
      'ORDER BY start_time, id',
      variables: [
        Variable<String>(day.toIso8601String()),
        Variable<int>(readingPlanId),
      ],
      readsFrom: {readingSessionTable},
    ).map((row) {
      return ReadingSessionRow(
        id: row.read<int>('id'),
        rsDate: row.read<String>('rs_date'),
        startTime: row.read<String>('start_time'),
        endTime: row.readNullable<String>('end_time'),
        readSeconds: row.read<int>('read_seconds'),
        verses: row.read<int>('verses'),
        readingPlanId: row.read<int>('reading_plan_id'),
        isManual: row.read<int>('is_manual'),
      );
    }).get();
  }

  @override
  int get schemaVersion => 9;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async {
      info("Creating reading session database");
      final sql = await rootBundle.loadString(
        'assets/schemas/reading_session.sql',
      );
      await _executeSqlBatch(sql);
      final verseStateRepository = _migrationVerseStateRepository();
      await verseStateRepository.materializeAll();
    },
    onUpgrade: (_, oldVersion, newVersion) async {
      info(
        "Upgrading reading session database from $oldVersion to $newVersion",
      );
      for (int v = oldVersion + 1; v <= newVersion; v++) {
        final file = 'assets/schemas/reading_session_$v.sql';
        final sql = await rootBundle.loadString(file);
        await _executeSqlBatch(sql);
        if (v == 3) {
          await _applyLegacyDailyGoal();
        }
        if (v == 4) {
          final verseStateRepository = _migrationVerseStateRepository();
          await verseStateRepository.materializeAll();
        }
      }
    },
  );

  VerseStateRepository _migrationVerseStateRepository() {
    return VerseStateRepository(
      this,
      verseInventoryProvider: _verseInventoryProvider,
    );
  }

  Future<void> _executeSqlBatch(String sql) async {
    final statements = sql
        .split(RegExp(r';\s*\n'))
        .where((s) => s.trim().isNotEmpty);

    for (final statement in statements) {
      await customStatement(statement);
    }
  }

  // Legacy goals were user preferences that we have to now inject into the database.
  Future<void> _applyLegacyDailyGoal() async {
    final goal = _parseLegacyDailyGoal(_legacyDailyGoal());
    if (goal == null) return;

    await customUpdate(
      'UPDATE reading_plan SET goal_type = ?, goal_value = ? WHERE id = 1',
      variables: [
        Variable<String>(goal.type.storageValue),
        Variable<int>(goal.value),
      ],
      updates: {readingPlanTable},
      updateKind: UpdateKind.update,
    );
    info(
      'Restored legacy reading goal: ${goal.type.storageValue}-${goal.value}',
    );
  }

  static ({GoalType type, int value})? _parseLegacyDailyGoal(String? raw) {
    if (raw == null) return null;

    final parts = raw.split('-');
    final typeName = parts.isNotEmpty ? parts[0] : GoalType.minutes.name;
    final valueText = parts.length > 1 ? parts[1] : '10';
    final type = typeName == GoalType.verses.name
        ? GoalType.verses
        : GoalType.minutes;
    final value = int.tryParse(valueText) ?? 10;
    if (value <= 0) return null;

    return (type: type, value: value);
  }

  @override
  Future<void> close() {
    _initFuture = null;
    return super.close();
  }
}
