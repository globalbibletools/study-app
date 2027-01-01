import 'package:drift/drift.dart';
import 'package:gbt/domains/reading_plans/backup_rows.dart';
import 'package:gbt/domains/reading_plans/model.dart' show GoalType;
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';

class ReadingPlanRepository {
  ReadingPlanRepository(this._database);

  final ReadingPlanDatabase _database;

  Future<ReadingPlan?> getById(int planId) async {
    final plan =
        await (_database.select(_database.readingPlanTable)
              ..where((t) => t.id.equals(planId))
              ..limit(1))
            .getSingleOrNull();
    if (plan == null) return null;

    final books =
        await (_database.select(_database.readingPlanBookTable)
              ..where((t) => t.readingPlanId.equals(planId))
              ..orderBy([(t) => OrderingTerm.asc(t.ord)]))
            .get();

    return _mapPlan(plan, [for (final book in books) book.bookId]);
  }

  Future<int> commit(ReadingPlan plan) async {
    final table = _database.readingPlanTable;
    final companion = ReadingPlanTableCompanion(
      planName: Value(plan.planName),
      createdAt: Value(plan.createdAt.toIso8601String()),
      goalType: Value(plan.goalType.storageValue),
      goalValue: Value(plan.goalValue),
      isBookmarked: Value(plan.isBookmarked ? 1 : 0),
    );
    final int planId;
    if (plan.id != 0) {
      planId = plan.id;
      await (_database.update(
        table,
      )..where((t) => t.id.equals(planId))).write(companion);
    } else {
      planId = await _database.into(table).insert(companion);
    }

    final bookTable = _database.readingPlanBookTable;
    await (_database.delete(
      bookTable,
    )..where((t) => t.readingPlanId.equals(planId))).go();

    await _database.batch((batch) {
      for (var i = 0; i < plan.bookIds.length; i++) {
        batch.insert(
          bookTable,
          ReadingPlanBookTableCompanion(
            readingPlanId: Value(planId),
            bookId: Value(plan.bookIds[i]),
            ord: Value(i + 1),
          ),
        );
      }
    });

    return planId;
  }

  Future<Map<String, List<Map<String, Object?>>>> exportAll() async {
    final planRows = await (_database.select(
      _database.readingPlanTable,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    final bookRows =
        await (_database.select(_database.readingPlanBookTable)..orderBy([
              (t) => OrderingTerm.asc(t.readingPlanId),
              (t) => OrderingTerm.asc(t.ord),
            ]))
            .get();

    return {
      'reading_plan': [
        for (final row in planRows)
          {
            'id': row.id,
            'plan_name': row.planName,
            'created_at': row.createdAt,
            'goal_type': row.goalType,
            'goal_value': row.goalValue,
            'is_bookmarked': row.isBookmarked,
          },
      ],
      'reading_plan_book': [
        for (final row in bookRows)
          {
            'reading_plan_id': row.readingPlanId,
            'book_id': row.bookId,
            'ord': row.ord,
          },
      ],
    };
  }

  static const _planColumns = [
    'id',
    'plan_name',
    'created_at',
    'goal_type',
    'goal_value',
    'is_bookmarked',
  ];

  static const _planBookColumns = ['reading_plan_id', 'book_id', 'ord'];

  Future<void> importAll(Map<String, Object?> tables) async {
    final planRows = parseBackupRows(tables['reading_plan'], 'reading_plan');
    final bookRows = parseBackupRows(
      tables['reading_plan_book'],
      'reading_plan_book',
    );

    await deleteAll();

    await _database.batch((batch) {
      for (final row in planRows) {
        final picked = pickBackupColumns(row, _planColumns);
        batch.insert(
          _database.readingPlanTable,
          ReadingPlanTableCompanion(
            id: backupOptionalInt(picked, 'id'),
            planName: backupRequiredText(picked, 'plan_name'),
            createdAt: backupRequiredText(picked, 'created_at'),
            goalType: backupOptionalText(picked, 'goal_type'),
            goalValue: backupRequiredInt(picked, 'goal_value'),
            isBookmarked: backupRequiredInt(picked, 'is_bookmarked'),
          ),
        );
      }
      for (final row in bookRows) {
        final picked = pickBackupColumns(row, _planBookColumns);
        batch.insert(
          _database.readingPlanBookTable,
          ReadingPlanBookTableCompanion(
            readingPlanId: backupRequiredInt(picked, 'reading_plan_id'),
            bookId: backupRequiredInt(picked, 'book_id'),
            ord: backupRequiredInt(picked, 'ord'),
          ),
        );
      }
    });
  }

  Future<void> deleteAll() async {
    await _database.delete(_database.readingPlanBookTable).go();
    await _database.delete(_database.readingPlanTable).go();
  }

  Future<void> delete(int planId) async {
    await (_database.delete(
      _database.readingPlanBookTable,
    )..where((t) => t.readingPlanId.equals(planId))).go();
    await (_database.delete(
      _database.readingPlanTable,
    )..where((t) => t.id.equals(planId))).go();
  }

  ReadingPlan _mapPlan(ReadingPlanRow row, List<int> bookIds) {
    return ReadingPlan(
      id: row.id,
      planName: row.planName,
      createdAt: DateTime.parse(row.createdAt),
      goalType: GoalType.fromStorage(row.goalType),
      goalValue: row.goalValue,
      isBookmarked: row.isBookmarked == 1,
      bookIds: bookIds,
    );
  }
}

class ReadingPlan {
  final int id; // 0 for new plans
  final String planName;
  final DateTime createdAt;
  final GoalType goalType;
  final int goalValue;
  final bool isBookmarked;
  final List<int> bookIds;

  ReadingPlan({
    required this.id,
    required this.planName,
    required this.createdAt,
    required this.goalType,
    required this.goalValue,
    required this.isBookmarked,
    required this.bookIds,
  });

  ReadingPlan copyWith({
    int? id,
    String? planName,
    DateTime? createdAt,
    GoalType? goalType,
    int? goalValue,
    bool? isBookmarked,
    List<int>? bookIds,
  }) {
    return ReadingPlan(
      id: id ?? this.id,
      planName: planName ?? this.planName,
      createdAt: createdAt ?? this.createdAt,
      goalType: goalType ?? this.goalType,
      goalValue: goalValue ?? this.goalValue,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      bookIds: bookIds ?? this.bookIds,
    );
  }

  factory ReadingPlan.fromMaps({
    required Map<String, dynamic> plan,
    required List<Map<String, dynamic>> books,
  }) {
    return ReadingPlan(
      id: plan['id'] as int,
      planName: plan['plan_name'],
      createdAt: DateTime.parse(plan['created_at']),
      goalType: GoalType.fromStorage(plan['goal_type'] as String?),
      goalValue: plan['goal_value'],
      isBookmarked: plan['is_bookmarked'] == 1,
      bookIds: [for (final book in books) book['book_id'] as int],
    );
  }

  Map<String, dynamic> toPlanMap() {
    return {
      'id': id,
      'plan_name': planName,
      'created_at': createdAt.toIso8601String(),
      'goal_type': goalType.storageValue,
      'goal_value': goalValue,
      'is_bookmarked': isBookmarked ? 1 : 0,
    };
  }

  List<Map<String, dynamic>> toBookMaps() {
    return [
      for (var i = 0; i < bookIds.length; i++)
        {'reading_plan_id': id, 'book_id': bookIds[i], 'ord': i + 1},
    ];
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    if (other is! ReadingPlan ||
        other.id != id ||
        other.planName != planName ||
        other.createdAt != createdAt ||
        other.goalType != goalType ||
        other.goalValue != goalValue ||
        other.isBookmarked != isBookmarked ||
        other.bookIds.length != bookIds.length) {
      return false;
    }
    for (var i = 0; i < bookIds.length; i++) {
      if (other.bookIds[i] != bookIds[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    planName,
    createdAt,
    goalType,
    goalValue,
    isBookmarked,
    Object.hashAll(bookIds),
  );
}
