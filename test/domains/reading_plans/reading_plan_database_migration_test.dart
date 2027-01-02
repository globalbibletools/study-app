import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/reading_plans/reading_plan_query_service.dart';
import 'package:gbt/domains/reading_plans/reading_plan_read_models.dart';
import 'package:gbt/domains/reading_plans/reading_plan_repository.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';
import 'package:gbt/domains/reading_plans/session_repository.dart';
import 'package:gbt/domains/reading_plans/verse_state_repository.dart';
import 'package:gbt/domains/reading_plans/reading_plan_unit_of_work.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite3;

import '../../fixtures/bible_navigation_fixture.dart';
import '../../fixtures/settings_repository_fixture.dart';

typedef _BookStatsSnapshot = ({int totalVerses, int versesRead});

_BookStatsSnapshot _snapshotOf(BookProgress book) =>
    (totalVerses: book.totalVerses, versesRead: book.versesRead);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late String databasePath;
  ReadingPlanDatabase? database;
  ReadingPlanQueryService? queries;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('rs_migration_test_');
    databasePath = p.join(tempDir.path, 'reading_session.db');
  });

  tearDown(() async {
    await database?.close();
    database = null;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> openReadingDatabase({String? legacyDailyGoal}) async {
    final settings = await createTestSettingsRepository(
      legacyDailyGoal: legacyDailyGoal,
    );
    final navigation = createTestBibleNavigation();
    database = ReadingPlanDatabase.atPath(
      databasePath,
      verseInventoryProvider: verseInventoryProviderFor(navigation),
      legacyDailyGoal: () => settings.legacyDailyGoal.value,
    );
    await database!.init();
    queries = ReadingPlanQueryService(
      database!,
      verseInventoryProvider: verseInventoryProviderFor(navigation),
    );
  }

  Future<Map<int, _BookStatsSnapshot>> bookStats(int planId) async {
    final summary = await queries!.getPlanSummary(planId);
    return {
      for (final entry in summary!.bookProgress.entries)
        entry.key: _snapshotOf(entry.value),
    };
  }

  Future<List<Map<String, Object?>>> logsForSession(int sessionId) async {
    final rows = await ReadingPlanUnitOfWork.run(
      database!,
      (uow) => uow.sessionLog.exportAll(),
    );
    return [
      for (final row in rows)
        if (row['rs_session_id'] == sessionId) row,
    ];
  }

  Future<List<Map<String, Object?>>> query(String sql) async {
    final rows = await database!.customSelect(sql).get();
    return [for (final row in rows) Map<String, Object?>.from(row.data)];
  }

  Future<void> expectV9Schema() async {
    expect((await query('PRAGMA user_version')).single['user_version'], 9);

    final tableNames = (await query(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    )).map((row) => row['name']).toSet();
    expect(
      tableNames,
      containsAll([
        'reading_plan',
        'reading_plan_book',
        'rs_session',
        'rs_log',
        'rs_verse_state',
        'rs_day_summary',
      ]),
    );
    expect(
      tableNames.intersection({'rs_daily_log', 'rs_stats', 'rs_book_progress'}),
      isEmpty,
    );

    final indexNames = (await query(
      "SELECT name FROM sqlite_master WHERE type = 'index'",
    )).map((row) => row['name']).toSet();
    expect(indexNames, contains('idx_rs_verse_state_plan_book'));
    expect(indexNames, isNot(contains('hash_type_date')));
    expect(indexNames, isNot(contains('hash_rs_book_progress')));

    final planColumns = (await query(
      'PRAGMA table_info(reading_plan)',
    )).map((row) => row['name']).toList();
    expect(planColumns, [
      'id',
      'plan_name',
      'created_at',
      'goal_type',
      'goal_value',
      'is_bookmarked',
    ]);

    final planBookInfo = await query('PRAGMA table_info(reading_plan_book)');
    expect(planBookInfo.map((row) => row['name']).toList(), [
      'reading_plan_id',
      'book_id',
      'ord',
    ]);
    expect(planBookInfo.map((row) => row['pk']).toList(), [1, 2, 0]);

    expect(await query('PRAGMA foreign_key_check'), isEmpty);
  }

  int verseCountFor(int bookId) {
    return createTestVerseInventory(
      bookIds: {bookId},
    ).values.fold<int>(0, (total, verses) => total + verses.length);
  }

  Future<void> createV2Database({
    bool versesReadLast = false,
    required void Function(sqlite3.Database db) seed,
  }) async {
    final progressColumns = versesReadLast
        ? '''
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    book_id INT NOT NULL,
    chapter INT NOT NULL,
    verse INT NOT NULL,
    chapters_read INT NOT NULL,
    updated_at DATETIME NOT NULL,
    verses_read INT NOT NULL DEFAULT 0
'''
        : '''
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    book_id INT NOT NULL,
    chapter INT NOT NULL,
    verse INT NOT NULL,
    chapters_read INT NOT NULL,
    verses_read INT NOT NULL DEFAULT 0,
    updated_at DATETIME NOT NULL
''';

    final db = sqlite3.sqlite3.open(databasePath);
    db.execute('PRAGMA user_version = 2;');
    db.execute('''
CREATE TABLE rs_daily_log (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    rs_date DATE NOT NULL,
    start_time TIMESTAMP NOT NULL,
    end_time TIMESTAMP,
    verses INT NOT NULL
);
''');
    db.execute('''
CREATE TABLE rs_log (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    rs_daily_log_id INTEGER NOT NULL,
    book_id INTEGER NOT NULL,
    chapter INTEGER NOT NULL,
    verse INTEGER NOT NULL,
    date_time TIMESTAMP NOT NULL,
    FOREIGN KEY (rs_daily_log_id) REFERENCES rs_daily_log(id)
);
''');
    db.execute('''
CREATE TABLE rs_stats (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    type VARCHAR(1) NOT NULL,
    stats_date DATE NOT NULL,
    rs_seconds INT NOT NULL,
    rs_verses INT NOT NULL,
    goal_reached INT NOT NULL
);
''');
    db.execute(
      'CREATE UNIQUE INDEX hash_type_date ON rs_stats(type, stats_date);',
    );
    db.execute('''
CREATE TABLE rs_book_progress (
$progressColumns);
''');
    db.execute(
      'CREATE UNIQUE INDEX hash_rs_book_progress '
      'ON rs_book_progress(book_id);',
    );
    seed(db);
    db.close();
  }

  test('creates a fresh v9 database with the current schema', () async {
    await openReadingDatabase();

    await expectV9Schema();

    final plan = (await ReadingPlanUnitOfWork.run(
      database!,
      (uow) => uow.readingPlans.getById(1),
    ))!;
    expect(
      plan,
      ReadingPlan(
        id: 1,
        planName: 'Whole Bible',
        createdAt: plan.createdAt,
        goalType: GoalType.minutes,
        goalValue: 10,
        isBookmarked: false,
        bookIds: [for (var bookId = 1; bookId <= 66; bookId++) bookId],
      ),
    );

    expect(
      await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.session.exportAll(),
      ),
      isEmpty,
    );
    expect(
      await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.sessionLog.exportAll(),
      ),
      isEmpty,
    );
    expect(
      await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.daySummary.exportAll(),
      ),
      isEmpty,
    );

    final stats = await bookStats(1);
    expect(stats.keys.toSet(), {
      for (var bookId = 1; bookId <= 66; bookId++) bookId,
    });
    expect(stats[63]!, (totalVerses: 13, versesRead: 0));
  });

  test('upgrades a released v2 database through every step to v9', () async {
    const startStr = '2026-05-01T10:00:00.000';
    const endStr = '2026-05-01T10:15:30.000';

    await createV2Database(
      versesReadLast: true,
      seed: (db) {
        db.execute('''
INSERT INTO rs_daily_log (id, rs_date, start_time, end_time, verses)
VALUES (1, '2026-05-01', '$startStr', '$endStr', 25);

INSERT INTO rs_log (id, rs_daily_log_id, book_id, chapter, verse, date_time)
VALUES
  (1, 1, 1, 1, 1, '$startStr'),
  (2, 1, 1, 1, 2, '$startStr'),
  (3, 1, 1, 1, 3, '$startStr'),
  (4, 1, 40, 1, 1, '$startStr');

INSERT INTO rs_stats (id, type, stats_date, rs_seconds, rs_verses, goal_reached)
VALUES (1, 'D', '2026-05-01', 930, 25, 1);

INSERT INTO rs_book_progress
    (id, book_id, chapter, verse, chapters_read, verses_read, updated_at)
VALUES
  (1, 1, 1, 4, 0, 3, '2026-05-01T10:15:30.000'),
  (2, 40, 1, 2, 0, 1, '2026-05-02T11:00:00.000');
''');
      },
    );

    await openReadingDatabase(legacyDailyGoal: 'verses-15');

    await expectV9Schema();

    final plan = (await ReadingPlanUnitOfWork.run(
      database!,
      (uow) => uow.readingPlans.getById(1),
    ))!;
    expect(
      plan,
      ReadingPlan(
        id: 1,
        planName: 'Whole Bible',
        createdAt: plan.createdAt,
        goalType: GoalType.verses,
        goalValue: 15,
        isBookmarked: false,
        bookIds: [for (var bookId = 1; bookId <= 66; bookId++) bookId],
      ),
    );

    expect(
      await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.session.getById(1),
      ),
      Session(
        id: 1,
        rsDate: DateTime.parse('2026-05-01'),
        startTime: DateTime.parse(startStr),
        endTime: DateTime.parse(endStr),
        readSeconds: 930,
        verses: 25,
        readingPlanId: 1,
        isManual: false,
      ),
    );

    expect(await logsForSession(1), [
      {
        'id': 1,
        'rs_session_id': 1,
        'reading_plan_id': 1,
        'book_id': 1,
        'chapter': 1,
        'verse': 1,
        'date_time': startStr,
      },
      {
        'id': 2,
        'rs_session_id': 1,
        'reading_plan_id': 1,
        'book_id': 1,
        'chapter': 1,
        'verse': 2,
        'date_time': startStr,
      },
      {
        'id': 3,
        'rs_session_id': 1,
        'reading_plan_id': 1,
        'book_id': 1,
        'chapter': 1,
        'verse': 3,
        'date_time': startStr,
      },
      {
        'id': 4,
        'rs_session_id': 1,
        'reading_plan_id': 1,
        'book_id': 40,
        'chapter': 1,
        'verse': 1,
        'date_time': startStr,
      },
    ]);

    expect(
      await queries!.getDayProgress(1, DateTime(2026, 5, 1)),
      DailyProgress(
        day: DateTime(2026, 5, 1),
        seconds: 930,
        verses: 25,
        goal: DailyGoal(GoalType.verses, 15),
        goalReached: true,
      ),
    );

    expect(
      await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.verseState.getReadCount(1, 1, 1, 1),
      ),
      1,
    );
    expect(
      await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.verseState.getReadCount(1, 1, 1, 2),
      ),
      1,
    );
    expect(
      await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.verseState.getReadCount(1, 1, 1, 3),
      ),
      1,
    );
    expect(
      await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.verseState.getReadCount(1, 40, 1, 1),
      ),
      1,
    );
    expect(
      await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.verseState.getReadCount(1, 1, 1, 4),
      ),
      0,
    );
    expect(
      await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.verseState.getReadCount(1, 63, 1, 1),
      ),
      0,
    );

    final stats = await bookStats(1);
    expect(stats.keys, hasLength(66));
    expect(stats[1]!, (totalVerses: verseCountFor(1), versesRead: 3));
    expect(stats[40]!, (totalVerses: verseCountFor(40), versesRead: 1));
    expect(stats[63]!, (totalVerses: 13, versesRead: 0));
    expect(
      await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.verseState.getReadCount(1, 1, 1, 3),
      ),
      1,
    );
    expect(
      await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.verseState.getReadCount(1, 1, 1, 4),
      ),
      0,
    );
    expect(
      await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.verseState.getReadCount(1, 40, 1, 2),
      ),
      0,
    );
  });

  test(
    'upgrades v2 sessions with finalization, read times, and summaries',
    () async {
      await createV2Database(
        seed: (db) {
          db.execute('''
INSERT INTO rs_daily_log (id, rs_date, start_time, end_time, verses)
VALUES
  (1, '2026-06-01T00:00:00.000', '2026-06-01T10:00:00.000', '2026-06-01T10:10:00.000', 15),
  (2, '2026-06-01T00:00:00.000', '2026-06-01T11:00:00.000', '2026-06-01T11:05:30.000', 10),
  (3, '2026-06-02T00:00:00.000', '2026-06-02T09:00:00.000', '2026-06-02T09:05:00.000', 5),
  (4, '2026-06-02T00:00:00.000', '2026-06-02T09:45:00.000', null, 4),
  (5, '2026-06-03T00:00:00.000', '2026-06-03T08:00:00.000', null, 2),
  (6, '2026-06-04T00:00:00.000', '2026-06-04T07:00:00.000', null, 0);
''');
          db.execute('''
INSERT INTO rs_log (id, rs_daily_log_id, book_id, chapter, verse, date_time)
VALUES
  (1, 4, 1, 1, 1, '2026-06-02T09:46:00.000'),
  (2, 4, 1, 1, 2, '2026-06-02T09:48:00.000'),
  (3, 4, 1, 1, 3, '2026-06-02T09:49:00.000'),
  (4, 4, 1, 1, 4, '2026-06-02T09:50:00.000'),
  (5, 5, 1, 1, 1, '2026-06-03T08:01:00.000'),
  (6, 5, 1, 1, 2, '2026-06-03T08:02:00.000');
''');
          db.execute('''
INSERT INTO rs_stats (id, type, stats_date, rs_seconds, rs_verses, goal_reached)
VALUES
  (1, 'D', '2026-06-01T00:00:00.000', 930, 25, 1),
  (2, 'D', '2026-06-02T00:00:00.000', 300, 5, 0),
  (3, 'M', '2026-06-30T00:00:00.000', 9999, 99, 1);
''');
        },
      );

      await openReadingDatabase();

      final plan = (await ReadingPlanUnitOfWork.run(
        database!,
        (uow) => uow.readingPlans.getById(1),
      ))!;
      expect(plan.goalType, GoalType.minutes);
      expect(plan.goalValue, 10);

      final sessions = (await queries!.getDayActivity(
        1,
        DateTime(2026, 6, 1),
      )).sessions;
      expect(sessions, hasLength(2));
      expect(sessions[0].sessionId, 1);
      expect(sessions[0].readSeconds, 600);
      expect(sessions[1].sessionId, 2);
      expect(sessions[1].readSeconds, 330);

      expect(
        await ReadingPlanUnitOfWork.run(
          database!,
          (uow) => uow.session.getById(3),
        ),
        Session(
          id: 3,
          rsDate: DateTime(2026, 6, 2),
          startTime: DateTime.parse('2026-06-02T09:00:00.000'),
          endTime: DateTime.parse('2026-06-02T09:05:00.000'),
          readSeconds: 300,
          verses: 5,
          readingPlanId: 1,
          isManual: false,
        ),
      );
      expect(
        await ReadingPlanUnitOfWork.run(
          database!,
          (uow) => uow.session.getById(4),
        ),
        Session(
          id: 4,
          rsDate: DateTime(2026, 6, 2),
          startTime: DateTime.parse('2026-06-02T09:45:00.000'),
          endTime: DateTime.parse('2026-06-02T09:50:00.000'),
          readSeconds: 300,
          verses: 4,
          readingPlanId: 1,
          isManual: false,
        ),
      );
      expect(
        await ReadingPlanUnitOfWork.run(
          database!,
          (uow) => uow.session.getById(5),
        ),
        Session(
          id: 5,
          rsDate: DateTime(2026, 6, 3),
          startTime: DateTime.parse('2026-06-03T08:00:00.000'),
          endTime: DateTime.parse('2026-06-03T08:02:00.000'),
          readSeconds: 120,
          verses: 2,
          readingPlanId: 1,
          isManual: false,
        ),
      );
      expect(
        await ReadingPlanUnitOfWork.run(
          database!,
          (uow) => uow.session.getById(6),
        ),
        Session(
          id: 6,
          rsDate: DateTime(2026, 6, 4),
          startTime: DateTime.parse('2026-06-04T07:00:00.000'),
          verses: 0,
          readingPlanId: 1,
          isManual: false,
        ),
      );

      expect(await logsForSession(4), hasLength(4));
      expect(await logsForSession(5), hasLength(2));

      expect(await queries!.getMonthDayProgress(1, DateTime(2026, 6, 1)), {
        1: DailyProgress(
          day: DateTime(2026, 6, 1),
          seconds: 930,
          verses: 25,
          goal: DailyGoal(GoalType.minutes, 10),
          goalReached: true,
        ),
        2: DailyProgress(
          day: DateTime(2026, 6, 2),
          seconds: 600,
          verses: 9,
          goal: DailyGoal(GoalType.minutes, 10),
          goalReached: false,
        ),
        3: DailyProgress(
          day: DateTime(2026, 6, 3),
          seconds: 120,
          verses: 2,
          goal: DailyGoal(GoalType.minutes, 10),
          goalReached: false,
        ),
        4: DailyProgress(
          day: DateTime(2026, 6, 4),
          seconds: 0,
          verses: 0,
          goal: DailyGoal(GoalType.minutes, 10),
          goalReached: false,
        ),
      });
    },
  );
}
