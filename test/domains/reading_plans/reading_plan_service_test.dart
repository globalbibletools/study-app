import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/reading_plans/reading_plan_query_service.dart';
import 'package:gbt/domains/reading_plans/reading_plan_read_models.dart';
import 'package:gbt/domains/reading_plans/reading_plan_repository.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';
import 'package:gbt/domains/reading_plans/session_log_repository.dart';
import 'package:gbt/domains/reading_plans/session_repository.dart';
import 'package:gbt/domains/reading_plans/verse_state_repository.dart';
import 'package:gbt/domains/reading_plans/reading_plan_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/reading_plans/reading_plan_unit_of_work.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import '../../fixtures/bible_navigation_fixture.dart';
import '../../fixtures/settings_repository_fixture.dart';

typedef _BookStatsSnapshot = ({int totalVerses, int versesRead});

Matcher _notFoundError(String message) =>
    isA<StateError>().having((error) => error.message, 'message', message);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReadingPlanDatabase database;
  late ReadingPlanQueryService queries;
  late ReadingPlanService planService;

  setUp(() async {
    getIt.registerSingleton(await createTestSettingsRepository());
    final navigation = createTestBibleNavigation();
    getIt.registerSingleton(navigation);
    database = ReadingPlanDatabase.inMemory(
      verseInventoryProvider: verseInventoryProviderFor(navigation),
      legacyDailyGoal: () => null,
    );
    await database.init();
    getIt.registerSingleton<ReadingPlanDatabase>(database);
    queries = ReadingPlanQueryService(
      database,
      verseInventoryProvider: verseInventoryProviderFor(navigation),
    );
    planService = ReadingPlanService();
  });

  tearDown(() async {
    await database.close();
    await getIt.reset();
  });

  DateTime dayOnly(DateTime date) => DateTime(date.year, date.month, date.day);

  Future<Map<int, _BookStatsSnapshot>> bookStats(int planId) async {
    final summary = await queries.getPlanSummary(planId);
    if (summary == null) return const {};
    return {
      for (final entry in summary.bookProgress.entries)
        entry.key: (
          totalVerses: entry.value.totalVerses,
          versesRead: entry.value.versesRead,
        ),
    };
  }

  Future<List<Map<String, Object?>>> logsForSession(int sessionId) async {
    final rows = await ReadingPlanUnitOfWork.run(
      database,
      (uow) => uow.sessionLog.exportAll(),
    );
    return [
      for (final row in rows)
        if (row['rs_session_id'] == sessionId) row,
    ];
  }

  Future<void> expectMaterializedWithNoReads(
    int planId,
    List<int> bookIds,
  ) async {
    final progress = (await queries.getPlanSummary(planId))!.bookProgress;
    expect(progress.keys.toSet(), bookIds.toSet());

    for (final bookId in bookIds) {
      final inventory = createTestVerseInventory(bookIds: {bookId});
      final expectedVerses = inventory.values.fold<int>(
        0,
        (total, verses) => total + verses.length,
      );
      final book = progress[bookId]!;
      expect(book.totalVerses, expectedVerses, reason: 'book $bookId total');
      expect(book.versesRead, 0, reason: 'book $bookId read');

      for (final entry in inventory.entries) {
        final (_, chapter) = entry.key;
        for (final verse in entry.value) {
          expect(
            await ReadingPlanUnitOfWork.run(
              database,
              (uow) =>
                  uow.verseState.getReadCount(planId, bookId, chapter, verse),
            ),
            0,
            reason: 'book $bookId $chapter:$verse',
          );
        }
      }
    }
  }

  Future<Session> insertSession({
    required int planId,
    required DateTime date,
    int hour = 9,
    int readSeconds = 300,
    int verses = 2,
    bool isManual = true,
  }) {
    final day = dayOnly(date);
    final start = DateTime(day.year, day.month, day.day, hour);
    return ReadingPlanUnitOfWork.run(
      database,
      (uow) => uow.session.commit(
        Session(
          rsDate: day,
          startTime: start,
          endTime: start.add(Duration(seconds: readSeconds)),
          readSeconds: readSeconds,
          verses: verses,
          readingPlanId: planId,
          isManual: isManual,
        ),
      ),
    );
  }

  Future<void> insertLog(
    Session session, {
    required int bookId,
    int chapter = 1,
    int verse = 1,
  }) {
    return ReadingPlanUnitOfWork.run(
      database,
      (uow) => uow.sessionLog.append(
        SessionLogEntry(
          sessionId: session.id!,
          readingPlanId: session.readingPlanId,
          bookId: bookId,
          chapter: chapter,
          verse: verse,
          dateTime: session.startTime,
        ),
      ),
    );
  }

  group('saveReadingPlan', () {
    test('creates a plan and materializes verse state', () async {
      final before = DateTime.now();
      final planId = await planService.saveReadingPlan(
        planName: 'Morning Reading',
        goalType: GoalType.verses,
        goalValue: 20,
        bookIds: [63, 64],
      );
      final after = DateTime.now();

      final fetched = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.readingPlans.getById(planId),
      ))!;
      expect(fetched.createdAt.isBefore(before), isFalse);
      expect(fetched.createdAt.isAfter(after), isFalse);
      expect(
        fetched,
        ReadingPlan(
          id: planId,
          planName: 'Morning Reading',
          createdAt: fetched.createdAt,
          goalType: GoalType.verses,
          goalValue: 20,
          isBookmarked: false,
          bookIds: [63, 64],
        ),
      );

      await expectMaterializedWithNoReads(planId, [63, 64]);
    });

    test(
      'updates an existing plan, preserving id, createdAt, and bookmark',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Original',
          goalType: GoalType.verses,
          goalValue: 10,
          bookIds: [63],
        );
        await planService.setReadingPlanBookmark(planId, true);
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.verseState.markRead(
            planId,
            63,
            1,
            1,
            timestamp: DateTime(2026, 11, 1, 9),
          ),
        );

        final before = (await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.readingPlans.getById(planId),
        ))!;
        final book63Before = (await bookStats(planId))[63]!;
        expect(book63Before.versesRead, 1);
        expect(
          await ReadingPlanUnitOfWork.run(
            database,
            (uow) => uow.verseState.getReadCount(planId, 63, 1, 1),
          ),
          1,
        );
        expect(
          await ReadingPlanUnitOfWork.run(
            database,
            (uow) => uow.verseState.getReadCount(planId, 63, 1, 2),
          ),
          0,
        );

        final savedId = await planService.saveReadingPlan(
          planId: planId,
          planName: 'Renamed',
          goalType: GoalType.minutes,
          goalValue: 5,
          bookIds: [63, 64],
        );

        expect(savedId, planId);
        expect(
          await ReadingPlanUnitOfWork.run(
            database,
            (uow) => uow.readingPlans.getById(planId),
          ),
          before.copyWith(
            planName: 'Renamed',
            goalType: GoalType.minutes,
            goalValue: 5,
            bookIds: [63, 64],
          ),
        );
        expect((await bookStats(planId))[63], book63Before);
      },
    );

    test(
      'materializes verse state for books added to an existing plan',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Growing Plan',
          goalType: GoalType.verses,
          goalValue: 10,
          bookIds: [63],
        );

        final before = await bookStats(planId);
        expect(before.keys.toSet(), {63});
        expect(before.containsKey(64), isFalse);
        final book63Before = before[63]!;

        await planService.saveReadingPlan(
          planId: planId,
          planName: 'Growing Plan',
          goalType: GoalType.verses,
          goalValue: 10,
          bookIds: [63, 64],
        );

        final after = await bookStats(planId);
        expect(after.keys.toSet(), {63, 64});
        expect(after[63], book63Before);
        expect(after[64], (totalVerses: 15, versesRead: 0));

        final inventory = createTestVerseInventory(bookIds: {64});
        for (final entry in inventory.entries) {
          final (_, chapter) = entry.key;
          for (final verse in entry.value) {
            expect(
              await ReadingPlanUnitOfWork.run(
                database,
                (uow) =>
                    uow.verseState.getReadCount(planId, 64, chapter, verse),
              ),
              0,
              reason: 'book 64 $chapter:$verse',
            );
          }
        }
      },
    );

    test('rolls back when book ids are duplicated', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Stable',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [63],
      );
      final plansBefore = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.readingPlans.exportAll(),
      );

      await expectLater(
        planService.saveReadingPlan(
          planId: planId,
          planName: 'Broken',
          goalType: GoalType.minutes,
          goalValue: 1,
          bookIds: [64, 64],
        ),
        throwsA(isA<SqliteException>()),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.readingPlans.exportAll(),
        ),
        plansBefore,
      );
    });

    test('throws for a missing plan id', () async {
      final plansBefore = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.readingPlans.exportAll(),
      );

      await expectLater(
        planService.saveReadingPlan(
          planId: 99999,
          planName: 'New From Missing',
          goalType: GoalType.minutes,
          goalValue: 3,
          bookIds: [65],
        ),
        throwsA(_notFoundError('Reading plan not found: 99999')),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.readingPlans.exportAll(),
        ),
        plansBefore,
      );
    });
  });

  group('setReadingPlanBookmark', () {
    test('updates the whole plan record for true and false', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Bookmark Test',
        goalType: GoalType.verses,
        goalValue: 7,
        bookIds: [63, 64],
      );
      final before = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.readingPlans.getById(planId),
      ))!;

      await planService.setReadingPlanBookmark(planId, true);
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.readingPlans.getById(planId),
        ),
        before.copyWith(isBookmarked: true),
      );

      await planService.setReadingPlanBookmark(planId, false);
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.readingPlans.getById(planId),
        ),
        before.copyWith(isBookmarked: false),
      );
    });

    test('throws for a missing plan id', () async {
      final plansBefore = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.readingPlans.exportAll(),
      );

      await expectLater(
        planService.setReadingPlanBookmark(99999, true),
        throwsA(_notFoundError('Reading plan not found: 99999')),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.readingPlans.exportAll(),
        ),
        plansBefore,
      );
    });
  });

  group('deleteReadingPlan', () {
    test('removes the plan and all of its dependent rows', () async {
      final planA = await planService.saveReadingPlan(
        planName: 'Plan A',
        goalType: GoalType.verses,
        goalValue: 5,
        bookIds: [63],
      );
      final planB = await planService.saveReadingPlan(
        planName: 'Plan B',
        goalType: GoalType.verses,
        goalValue: 5,
        bookIds: [64],
      );
      final firstDay = DateTime(2026, 11, 20);
      final secondDay = DateTime(2026, 11, 21);

      final aFirst = await insertSession(
        planId: planA,
        date: firstDay,
        hour: 8,
      );
      final aSecond = await insertSession(
        planId: planA,
        date: secondDay,
        hour: 9,
      );
      await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.daySummary.upsert(planA, firstDay),
      );
      await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.daySummary.upsert(planA, secondDay),
      );
      await insertLog(aFirst, bookId: 63, verse: 1);
      await insertLog(aSecond, bookId: 63, verse: 2);
      await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.verseState.markRead(
          planA,
          63,
          1,
          1,
          timestamp: DateTime(2026, 11, 20, 8),
        ),
      );

      final bSession = await insertSession(
        planId: planB,
        date: firstDay,
        hour: 10,
      );
      await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.daySummary.upsert(planB, firstDay),
      );
      await insertLog(bSession, bookId: 64);
      await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.verseState.markRead(
          planB,
          64,
          1,
          1,
          timestamp: DateTime(2026, 11, 20, 10),
        ),
      );

      final planBBefore = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.readingPlans.getById(planB),
      ))!;
      final bSessionsBefore = (await queries.getDayActivity(
        planB,
        firstDay,
      )).sessions;
      final bSummaryBefore = await queries.getDayProgress(planB, firstDay);
      final bStatsBefore = await bookStats(planB);
      final bLogBefore = await logsForSession(bSession.id!);

      await planService.deleteReadingPlan(planA);

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.readingPlans.getById(planA),
        ),
        isNull,
      );
      expect((await queries.getDayActivity(planA, firstDay)).sessions, isEmpty);
      expect(
        (await queries.getDayActivity(planA, secondDay)).sessions,
        isEmpty,
      );
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(aFirst.id!),
        ),
        isNull,
      );
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(aSecond.id!),
        ),
        isNull,
      );
      expect(
        (await queries.getDayProgress(planA, firstDay)).hasSummary,
        isFalse,
      );
      expect(
        (await queries.getDayProgress(planA, secondDay)).hasSummary,
        isFalse,
      );
      expect(await bookStats(planA), isEmpty);
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.verseState.getReadCount(planA, 63, 1, 1),
        ),
        isNull,
      );
      expect(await logsForSession(aFirst.id!), isEmpty);
      expect(await logsForSession(aSecond.id!), isEmpty);

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.readingPlans.getById(planB),
        ),
        planBBefore,
      );
      expect(
        (await queries.getDayActivity(planB, firstDay)).sessions,
        bSessionsBefore,
      );
      expect(await queries.getDayProgress(planB, firstDay), bSummaryBefore);
      expect(await bookStats(planB), bStatsBefore);
      expect(await logsForSession(bSession.id!), bLogBefore);
    });

    test('throws for a missing plan id', () async {
      final plansBefore = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.readingPlans.exportAll(),
      );

      await expectLater(
        planService.deleteReadingPlan(99999),
        throwsA(_notFoundError('Reading plan not found: 99999')),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.readingPlans.exportAll(),
        ),
        plansBefore,
      );
    });
  });

  group('addManualSession', () {
    test('records the session and today\'s day summary', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Manual Session Test',
        goalType: GoalType.minutes,
        goalValue: 10,
        bookIds: [63],
      );
      final requested = DateTime.now();
      final day = dayOnly(requested);
      final before = requested;

      await planService.addManualSession(
        readingPlanId: planId,
        date: requested,
        minutes: 12.5,
        verses: 8,
      );
      final after = DateTime.now();

      final saved = (await queries.getDayActivity(planId, day)).sessions.single;
      expect(saved.startTime.isBefore(before), isFalse);
      expect(saved.startTime.isAfter(after), isFalse);
      expect(
        saved,
        SessionActivity(
          sessionId: saved.sessionId,
          startTime: saved.startTime,
          endTime: saved.startTime.add(const Duration(seconds: 750)),
          readSeconds: 750,
          verses: 8,
          isManual: true,
          ranges: const [],
        ),
      );

      expect(
        await queries.getDayProgress(planId, day),
        DailyProgress(
          day: day,
          seconds: 750,
          verses: 8,
          goal: DailyGoal(GoalType.minutes, 10),
          goalReached: true,
        ),
      );

      expect(await logsForSession(saved.sessionId), isEmpty);
      await expectMaterializedWithNoReads(planId, [63]);
    });

    test('preserves a past day\'s stored goal snapshot', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Past Snapshot Test',
        goalType: GoalType.verses,
        goalValue: 5,
        bookIds: [63],
      );
      final pastDay = dayOnly(
        DateTime.now().subtract(const Duration(days: 30)),
      );

      await planService.addManualSession(
        readingPlanId: planId,
        date: pastDay,
        minutes: 4,
        verses: 4,
      );
      expect(
        await queries.getDayProgress(planId, pastDay),
        DailyProgress(
          day: pastDay,
          seconds: 240,
          verses: 4,
          goal: DailyGoal(GoalType.verses, 5),
          goalReached: false,
        ),
      );

      final planBefore = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.readingPlans.getById(planId),
      ))!;
      final updatedId = await planService.saveReadingPlan(
        planId: planId,
        planName: planBefore.planName,
        goalType: GoalType.minutes,
        goalValue: 20,
        bookIds: planBefore.bookIds,
      );
      expect(updatedId, planId);
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.readingPlans.getById(planId),
        ),
        planBefore.copyWith(goalType: GoalType.minutes, goalValue: 20),
      );

      await planService.addManualSession(
        readingPlanId: planId,
        date: pastDay,
        minutes: 6,
        verses: 2,
      );

      expect(
        await queries.getDayProgress(planId, pastDay),
        DailyProgress(
          day: pastDay,
          seconds: 600,
          verses: 6,
          goal: DailyGoal(GoalType.verses, 5),
          goalReached: true,
        ),
      );
      expect(
        (await queries.getDayActivity(planId, pastDay)).sessions,
        hasLength(2),
      );
    });

    test('rejects invalid input without writing anything', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Manual Validation Test',
        goalType: GoalType.verses,
        goalValue: 5,
        bookIds: [63],
      );
      final day = dayOnly(DateTime.now());

      final invalidInputs = <(double, int)>[
        (-1, 1),
        (1, -1),
        (0, 0),
        (double.nan, 1),
        (double.infinity, 1),
      ];
      for (final (minutes, verses) in invalidInputs) {
        await expectLater(
          planService.addManualSession(
            readingPlanId: planId,
            date: day,
            minutes: minutes,
            verses: verses,
          ),
          throwsArgumentError,
          reason: 'minutes=$minutes verses=$verses',
        );
      }

      expect((await queries.getDayActivity(planId, day)).sessions, isEmpty);
      expect((await queries.getDayProgress(planId, day)).hasSummary, isFalse);
    });

    test(
      'throws for a missing reading plan without writing anything',
      () async {
        final day = dayOnly(DateTime.now());

        await expectLater(
          planService.addManualSession(
            readingPlanId: 99999,
            date: day,
            minutes: 5,
            verses: 1,
          ),
          throwsA(_notFoundError('Reading plan not found: 99999')),
        );

        expect((await queries.getDayActivity(99999, day)).sessions, isEmpty);
        expect((await queries.getDayProgress(99999, day)).hasSummary, isFalse);
      },
    );
  });

  group('deleteManualSession', () {
    test('recomputes day summaries and respects goal snapshots', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Manual Delete Test',
        goalType: GoalType.minutes,
        goalValue: 10,
        bookIds: [63],
      );
      final today = dayOnly(DateTime.now());

      await planService.addManualSession(
        readingPlanId: planId,
        date: today,
        minutes: 6,
        verses: 4,
      );
      final first = ((await queries.getDayActivity(
        planId,
        today,
      )).sessions).single;
      await planService.addManualSession(
        readingPlanId: planId,
        date: today,
        minutes: 5,
        verses: 2,
      );
      final second = (await queries.getDayActivity(planId, today)).sessions
          .singleWhere((session) => session.sessionId != first.sessionId);
      final firstBefore = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(first.sessionId),
      ))!;
      final secondBefore = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(second.sessionId),
      ))!;

      await planService.deleteManualSession(firstBefore.id!);

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(firstBefore.id!),
        ),
        isNull,
      );
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(secondBefore.id!),
        ),
        secondBefore,
      );
      expect(
        await queries.getDayProgress(planId, today),
        DailyProgress(
          day: today,
          seconds: secondBefore.readSeconds,
          verses: secondBefore.verses,
          goal: DailyGoal(GoalType.minutes, 10),
          goalReached: secondBefore.readSeconds >= 10 * 60,
        ),
      );

      await planService.deleteManualSession(secondBefore.id!);

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(secondBefore.id!),
        ),
        isNull,
      );
      expect((await queries.getDayProgress(planId, today)).hasSummary, isFalse);
      expect((await queries.getDayActivity(planId, today)).sessions, isEmpty);

      final pastDay = dayOnly(
        DateTime.now().subtract(const Duration(days: 30)),
      );
      await planService.addManualSession(
        readingPlanId: planId,
        date: pastDay,
        minutes: 4,
        verses: 4,
      );
      await planService.addManualSession(
        readingPlanId: planId,
        date: pastDay,
        minutes: 2,
        verses: 1,
      );
      final pastSessions = (await queries.getDayActivity(
        planId,
        pastDay,
      )).sessions;
      expect(pastSessions, hasLength(2));

      final plan = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.readingPlans.getById(planId),
      ))!;
      await planService.saveReadingPlan(
        planId: planId,
        planName: plan.planName,
        goalType: GoalType.minutes,
        goalValue: 20,
        bookIds: plan.bookIds,
      );

      final deleted = pastSessions.first;
      final remaining = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(pastSessions.last.sessionId),
      ))!;
      await planService.deleteManualSession(deleted.sessionId);

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(deleted.sessionId),
        ),
        isNull,
      );
      expect(
        await queries.getDayProgress(planId, pastDay),
        DailyProgress(
          day: pastDay,
          seconds: remaining.readSeconds,
          verses: remaining.verses,
          goal: DailyGoal(GoalType.minutes, 10),
          goalReached: remaining.readSeconds >= 10 * 60,
        ),
      );
    });

    test(
      'removes the day summary when the deleted session is the last one',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Last Session Test',
          goalType: GoalType.minutes,
          goalValue: 10,
          bookIds: [63],
        );
        final day = dayOnly(DateTime.now());

        await planService.addManualSession(
          readingPlanId: planId,
          date: day,
          minutes: 5,
          verses: 2,
        );
        final session = (await queries.getDayActivity(
          planId,
          day,
        )).sessions.single;
        expect(
          await queries.getDayProgress(planId, day),
          DailyProgress(
            day: day,
            seconds: 300,
            verses: 2,
            goal: DailyGoal(GoalType.minutes, 10),
            goalReached: false,
          ),
        );

        await planService.deleteManualSession(session.sessionId);

        expect(
          await ReadingPlanUnitOfWork.run(
            database,
            (uow) => uow.session.getById(session.sessionId),
          ),
          isNull,
        );
        expect((await queries.getDayActivity(planId, day)).sessions, isEmpty);
        expect((await queries.getDayProgress(planId, day)).hasSummary, isFalse);
      },
    );

    test('rejects a non-manual session without changing it', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Non-Manual Session Test',
        goalType: GoalType.verses,
        goalValue: 5,
        bookIds: [63],
      );
      final session = await insertSession(
        planId: planId,
        date: DateTime(2026, 11, 18),
        isManual: false,
      );
      final before = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(session.id!),
      ))!;

      await expectLater(
        planService.deleteManualSession(session.id!),
        throwsStateError,
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(session.id!),
        ),
        before,
      );
    });

    test('throws for a missing session without changing anything', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Missing Session Test',
        goalType: GoalType.minutes,
        goalValue: 10,
        bookIds: [63],
      );
      final pastDay = dayOnly(DateTime.now().subtract(const Duration(days: 7)));
      await planService.addManualSession(
        readingPlanId: planId,
        date: pastDay,
        minutes: 3,
        verses: 2,
      );

      final sessionsBefore = (await queries.getDayActivity(
        planId,
        pastDay,
      )).sessions;
      final summaryBefore = await queries.getDayProgress(planId, pastDay);

      await expectLater(
        planService.deleteManualSession(999999),
        throwsA(_notFoundError('Session not found: 999999')),
      );

      expect(
        (await queries.getDayActivity(planId, pastDay)).sessions,
        sessionsBefore,
      );
      expect(await queries.getDayProgress(planId, pastDay), summaryBefore);
    });
  });
}
