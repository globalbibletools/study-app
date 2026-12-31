import 'package:drift/drift.dart';
import 'package:gbt/domains/reading_plans/backup_rows.dart';
import 'package:gbt/domains/reading_plans/model.dart';
import 'package:gbt/domains/reading_plans/model.dart' as model show dayString;
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';

class DaySummaryRepository {
  DaySummaryRepository(
    this._database, {
    required void Function() ensureNotClosed,
  }) : _ensureNotClosed = ensureNotClosed;

  final ReadingPlanDatabase _database;
  final void Function() _ensureNotClosed;

  Future<void> upsert(
    int readingPlanId,
    DateTime date, {
    bool preserveStoredGoalSnapshot = false,
  }) async {
    _ensureNotClosed();
    final totals = await _database
        .customSelect(
          'SELECT coalesce(sum(read_seconds), 0) AS rs_seconds, '
          'coalesce(sum(verses), 0) AS rs_verses '
          'FROM rs_session '
          'WHERE reading_plan_id = ? AND date(rs_date) = date(?)',
          variables: [
            Variable<int>(readingPlanId),
            Variable<String>(date.toIso8601String()),
          ],
          readsFrom: {_database.readingSessionTable},
        )
        .getSingle();

    final rsSeconds = totals.read<int?>('rs_seconds') ?? 0;
    final rsVerses = totals.read<int?>('rs_verses') ?? 0;

    String? storedGoalType;
    int? storedGoalValue;
    if (preserveStoredGoalSnapshot) {
      final stored =
          await (_database.select(_database.daySummaryTable)
                ..where(
                  (t) =>
                      t.readingPlanId.equals(readingPlanId) &
                      t.rsDate.equals(DaySummary.dayString(date)),
                )
                ..limit(1))
              .getSingleOrNull();
      if (stored != null) {
        storedGoalType = stored.goalType;
        storedGoalValue = stored.goalValue;
      }
    }
    if (storedGoalType == null || storedGoalValue == null) {
      final plan =
          await (_database.select(_database.readingPlanTable)
                ..where((t) => t.id.equals(readingPlanId))
                ..limit(1))
              .getSingleOrNull();
      storedGoalType = plan?.goalType;
      storedGoalValue = plan?.goalValue;
    }

    final goalType = GoalType.fromStorage(storedGoalType);
    final goalValue = storedGoalValue ?? 0;
    final goalReached = goalType == GoalType.minutes
        ? rsSeconds >= goalValue * 60
        : rsVerses >= goalValue;

    await _database
        .into(_database.daySummaryTable)
        .insert(
          DaySummaryTableCompanion(
            readingPlanId: Value(readingPlanId),
            rsDate: Value(DaySummary.dayString(date)),
            rsSeconds: Value(rsSeconds),
            rsVerses: Value(rsVerses),
            goalType: Value(goalType.storageValue),
            goalValue: Value(goalValue),
            goalReached: Value(goalReached ? 1 : 0),
          ),
          mode: InsertMode.replace,
        );
  }

  Future<DaySummary?> get(int readingPlanId, DateTime date) async {
    _ensureNotClosed();
    final row =
        await (_database.select(_database.daySummaryTable)
              ..where(
                (t) =>
                    t.readingPlanId.equals(readingPlanId) &
                    t.rsDate.equals(DaySummary.dayString(date)),
              )
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _mapSummary(row);
  }

  Future<List<DaySummary>> listBetween(
    int readingPlanId,
    DateTime start,
    DateTime end,
  ) async {
    _ensureNotClosed();
    final rows =
        await (_database.select(_database.daySummaryTable)
              ..where(
                (t) =>
                    t.readingPlanId.equals(readingPlanId) &
                    t.rsDate.isBetweenValues(
                      DaySummary.dayString(start),
                      DaySummary.dayString(end),
                    ),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.rsDate)]))
            .get();

    return [for (final row in rows) _mapSummary(row)];
  }

  Future<List<Map<String, Object?>>> exportAll() async {
    _ensureNotClosed();
    final rows =
        await (_database.select(_database.daySummaryTable)..orderBy([
              (t) => OrderingTerm.asc(t.readingPlanId),
              (t) => OrderingTerm.asc(t.rsDate),
            ]))
            .get();
    return [
      for (final row in rows)
        {
          'reading_plan_id': row.readingPlanId,
          'rs_date': row.rsDate,
          'rs_seconds': row.rsSeconds,
          'rs_verses': row.rsVerses,
          'goal_type': row.goalType,
          'goal_value': row.goalValue,
          'goal_reached': row.goalReached,
        },
    ];
  }

  static const _summaryColumns = [
    'reading_plan_id',
    'rs_date',
    'rs_seconds',
    'rs_verses',
    'goal_type',
    'goal_value',
    'goal_reached',
  ];

  Future<void> importAll(Object? rows) async {
    _ensureNotClosed();
    final summaryRows = parseBackupRows(rows, 'rs_day_summary');

    await _database.delete(_database.daySummaryTable).go();

    await _database.batch((batch) {
      for (final row in summaryRows) {
        final picked = pickBackupColumns(row, _summaryColumns);
        batch.insert(
          _database.daySummaryTable,
          DaySummaryTableCompanion(
            readingPlanId: _requiredInt(picked, 'reading_plan_id'),
            rsDate: _requiredText(picked, 'rs_date'),
            rsSeconds: _requiredInt(picked, 'rs_seconds'),
            rsVerses: _requiredInt(picked, 'rs_verses'),
            goalType: _optionalText(picked, 'goal_type'),
            goalValue: _optionalInt(picked, 'goal_value'),
            goalReached: _optionalInt(picked, 'goal_reached'),
          ),
        );
      }
    });
  }

  Future<int> deleteForDay(int readingPlanId, DateTime date) async {
    _ensureNotClosed();
    return (_database.delete(_database.daySummaryTable)..where(
          (t) =>
              t.readingPlanId.equals(readingPlanId) &
              t.rsDate.equals(DaySummary.dayString(date)),
        ))
        .go();
  }

  Future<int> deleteForPlanId(int readingPlanId) async {
    _ensureNotClosed();
    return (_database.delete(
      _database.daySummaryTable,
    )..where((t) => t.readingPlanId.equals(readingPlanId))).go();
  }

  DaySummary _mapSummary(DaySummaryRow row) {
    return DaySummary(
      readingPlanId: row.readingPlanId,
      rsDate: DateTime.parse(row.rsDate),
      rsSeconds: row.rsSeconds,
      rsVerses: row.rsVerses,
      goalType: GoalType.fromStorage(row.goalType),
      goalValue: row.goalValue ?? 0,
      goalReached: row.goalReached == 1,
    );
  }
}

class DaySummary {
  const DaySummary({
    required this.readingPlanId,
    required this.rsDate,
    required this.rsSeconds,
    required this.rsVerses,
    required this.goalType,
    required this.goalValue,
    required this.goalReached,
  });

  final int readingPlanId;
  final DateTime rsDate;
  final int rsSeconds;
  final int rsVerses;
  final GoalType goalType;
  final int goalValue;
  final bool goalReached;

  factory DaySummary.fromMap(Map<String, Object?> map) {
    return DaySummary(
      readingPlanId: map['reading_plan_id'] as int,
      rsDate: DateTime.parse(map['rs_date'] as String),
      rsSeconds: map['rs_seconds'] as int,
      rsVerses: map['rs_verses'] as int,
      goalType: GoalType.fromStorage(map['goal_type'] as String?),
      goalValue: map['goal_value'] as int? ?? 0,
      goalReached: map['goal_reached'] == 1,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'reading_plan_id': readingPlanId,
      'rs_date': dayString(rsDate),
      'rs_seconds': rsSeconds,
      'rs_verses': rsVerses,
      'goal_type': goalType.storageValue,
      'goal_value': goalValue,
      'goal_reached': goalReached ? 1 : 0,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is DaySummary &&
        other.readingPlanId == readingPlanId &&
        other.rsDate == rsDate &&
        other.rsSeconds == rsSeconds &&
        other.rsVerses == rsVerses &&
        other.goalType == goalType &&
        other.goalValue == goalValue &&
        other.goalReached == goalReached;
  }

  @override
  int get hashCode => Object.hash(
    readingPlanId,
    rsDate,
    rsSeconds,
    rsVerses,
    goalType,
    goalValue,
    goalReached,
  );

  /// Formats a local date as the `YYYY-MM-DD` string stored in `rs_date`.
  static String dayString(DateTime date) => model.dayString(date);
}

Value<int> _optionalInt(Map<String, Object?> row, String key) {
  if (!row.containsKey(key) || row[key] == null) return const Value.absent();
  return Value((row[key] as num).toInt());
}

Value<int> _requiredInt(Map<String, Object?> row, String key) {
  return Value((row[key] as num).toInt());
}

Value<String> _requiredText(Map<String, Object?> row, String key) {
  return Value(row[key] as String);
}

Value<String?> _optionalText(Map<String, Object?> row, String key) {
  if (!row.containsKey(key)) return const Value.absent();
  return Value(row[key] as String?);
}
