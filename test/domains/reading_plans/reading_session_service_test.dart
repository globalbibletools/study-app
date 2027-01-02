import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/reading_plans/reading_plan_query_service.dart';
import 'package:gbt/domains/reading_plans/reading_plan_read_models.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';
import 'package:gbt/domains/reading_plans/session_log_repository.dart';
import 'package:gbt/domains/reading_plans/session_repository.dart';
import 'package:gbt/domains/reading_plans/verse_state_repository.dart';
import 'package:gbt/domains/reading_plans/reading_plan_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/reading_plans/reading_session_service.dart';
import 'package:gbt/domains/reading_plans/reading_plan_unit_of_work.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fixtures/bible_navigation_fixture.dart';
import '../../fixtures/settings_repository_fixture.dart';

typedef _BookStatsSnapshot = ({int totalVerses, int versesRead});

Matcher _notFoundError(String message) =>
    isA<StateError>().having((error) => error.message, 'message', message);

Matcher _staleSessionError() => isA<StateError>().having(
  (error) => error.message,
  'message',
  contains('Call rolloverSession first'),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReadingPlanDatabase database;
  late ReadingPlanQueryService queries;
  late ReadingPlanService planService;
  late ReadingSessionService sessionService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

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
    sessionService = ReadingSessionService();
  });

  tearDown(() async {
    await database.close();
    await getIt.reset();
  });

  DateTime dayOnly(DateTime date) => DateTime(date.year, date.month, date.day);

  Future<int> createPlan({
    String name = 'Test Plan',
    GoalType goalType = GoalType.verses,
    int goalValue = 5,
    List<int> bookIds = const [63],
  }) {
    return planService.saveReadingPlan(
      planName: name,
      goalType: goalType,
      goalValue: goalValue,
      bookIds: bookIds,
    );
  }

  Future<Session> insertSession({
    required int planId,
    required DateTime start,
    int readSeconds = 0,
    int verses = 0,
    bool isManual = false,
  }) {
    return ReadingPlanUnitOfWork.run(
      database,
      (uow) => uow.session.commit(
        Session(
          rsDate: dayOnly(start),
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

  Future<Map<String, Object?>> insertLog(
    Session session, {
    int bookId = 63,
    int chapter = 1,
    int verse = 1,
    DateTime? at,
  }) async {
    final id = await ReadingPlanUnitOfWork.run(
      database,
      (uow) => uow.sessionLog.append(
        SessionLogEntry(
          sessionId: session.id!,
          readingPlanId: session.readingPlanId,
          bookId: bookId,
          chapter: chapter,
          verse: verse,
          dateTime: at ?? session.startTime,
        ),
      ),
    );
    return {
      'id': id,
      'rs_session_id': session.id!,
      'reading_plan_id': session.readingPlanId,
      'book_id': bookId,
      'chapter': chapter,
      'verse': verse,
      'date_time': (at ?? session.startTime).toIso8601String(),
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

  Future<Map<int, _BookStatsSnapshot>> bookStats(int planId) async {
    final summary = await queries.getPlanSummary(planId);
    return {
      for (final entry in summary!.bookProgress.entries)
        entry.key: (
          totalVerses: entry.value.totalVerses,
          versesRead: entry.value.versesRead,
        ),
    };
  }

  group('startSession', () {
    test('creates an open session with zeroed totals for today', () async {
      final planId = await createPlan(bookIds: [63, 64]);
      final statsBefore = await bookStats(planId);

      final before = DateTime.now();
      final sessionId = (await sessionService.startSession(planId))!;
      final after = DateTime.now();

      final saved = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(sessionId),
      ))!;
      expect(saved.startTime.isBefore(before), isFalse);
      expect(saved.startTime.isAfter(after), isFalse);
      expect(saved.endTime, saved.startTime);
      final day = dayOnly(saved.startTime);
      expect(
        saved,
        Session(
          id: sessionId,
          rsDate: day,
          startTime: saved.startTime,
          endTime: saved.startTime,
          readSeconds: 0,
          verses: 0,
          readingPlanId: planId,
          isManual: false,
        ),
      );

      expect(await logsForSession(sessionId), isEmpty);
      expect((await queries.getDayProgress(planId, day)).hasSummary, isFalse);
      expect(await bookStats(planId), statsBefore);
    });

    test('throws for a missing plan', () async {
      final sessionsBefore = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.exportAll(),
      );
      final summariesBefore = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.daySummary.exportAll(),
      );

      await expectLater(
        sessionService.startSession(99999),
        throwsA(_notFoundError('Reading plan not found: 99999')),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.exportAll(),
        ),
        sessionsBefore,
      );
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.daySummary.exportAll(),
        ),
        summariesBefore,
      );
    });
  });

  group('endSession', () {
    test('closes the session and writes the day summary', () async {
      final planId = await createPlan();
      final day = dayOnly(DateTime.now());
      final session = await insertSession(
        planId: planId,
        start: day.add(const Duration(hours: 9)),
      );
      final before = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(session.id!),
      ))!;
      final at = day.add(const Duration(hours: 9, minutes: 5));
      final statsBefore = await bookStats(planId);

      await sessionService.endSession(session.id!, readSeconds: 300, at: at);

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(session.id!),
        ),
        before.copyWith(endTime: at, readSeconds: 300),
      );
      expect(
        await queries.getDayProgress(planId, day),
        DailyProgress(
          day: day,
          seconds: 300,
          verses: 0,
          goal: DailyGoal(GoalType.verses, 5),
          goalReached: false,
        ),
      );
      expect(await logsForSession(session.id!), isEmpty);
      expect(await bookStats(planId), statsBefore);
    });

    test('keeps the larger read time and totals every session', () async {
      final planId = await createPlan();
      final day = dayOnly(DateTime.now());
      final first = await insertSession(
        planId: planId,
        start: day.add(const Duration(hours: 9)),
        readSeconds: 300,
        verses: 2,
      );
      final second = await insertSession(
        planId: planId,
        start: day.add(const Duration(hours: 10)),
        readSeconds: 60,
        verses: 1,
      );
      final firstBefore = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(first.id!),
      ))!;
      final secondBefore = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(second.id!),
      ))!;
      final at = day.add(const Duration(hours: 9, minutes: 30));

      await sessionService.endSession(first.id!, readSeconds: 120, at: at);

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(first.id!),
        ),
        firstBefore.copyWith(endTime: at, readSeconds: 300),
      );
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(second.id!),
        ),
        secondBefore,
      );
      expect(
        await queries.getDayProgress(planId, day),
        DailyProgress(
          day: day,
          seconds: 360,
          verses: 3,
          goal: DailyGoal(GoalType.verses, 5),
          goalReached: false,
        ),
      );
    });

    test('throws for a missing session', () async {
      final sessionsBefore = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.exportAll(),
      );
      final summariesBefore = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.daySummary.exportAll(),
      );

      await expectLater(
        sessionService.endSession(999999, readSeconds: 60),
        throwsA(_notFoundError('Reading session not found: 999999')),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.exportAll(),
        ),
        sessionsBefore,
      );
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.daySummary.exportAll(),
        ),
        summariesBefore,
      );
    });

    test('throws for a stale session without changing it', () async {
      final planId = await createPlan();
      final today = dayOnly(DateTime.now());
      final yesterday = today.subtract(const Duration(days: 1));
      final session = await insertSession(
        planId: planId,
        start: yesterday.add(const Duration(hours: 9)),
        readSeconds: 300,
      );
      final before = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(session.id!),
      ))!;

      await expectLater(
        sessionService.endSession(
          session.id!,
          readSeconds: 600,
          at: today.add(const Duration(hours: 9)),
        ),
        throwsA(_staleSessionError()),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(session.id!),
        ),
        before,
      );
      expect(
        (await queries.getDayProgress(planId, yesterday)).hasSummary,
        isFalse,
      );
    });
  });

  group('setVerseRead', () {
    test(
      'marks a verse and updates the session, log, state, and summary',
      () async {
        final planId = await createPlan();
        final day = dayOnly(DateTime.now());
        final session = await insertSession(
          planId: planId,
          start: day.add(const Duration(hours: 9)),
        );
        final before = (await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(session.id!),
        ))!;
        final at = day.add(const Duration(hours: 9, minutes: 1));

        final result = await sessionService.setVerseRead(
          session.id!,
          bookId: 63,
          chapter: 1,
          verse: 1,
          read: true,
          at: at,
        );

        expect(result, isNull);
        expect(
          await ReadingPlanUnitOfWork.run(
            database,
            (uow) => uow.session.getById(session.id!),
          ),
          before.copyWith(verses: 1),
        );

        final logs = await logsForSession(session.id!);
        expect(logs, [
          {
            'id': logs.single['id'],
            'rs_session_id': session.id!,
            'reading_plan_id': planId,
            'book_id': 63,
            'chapter': 1,
            'verse': 1,
            'date_time': at.toIso8601String(),
          },
        ]);
        expect((await bookStats(planId))[63], (totalVerses: 13, versesRead: 1));
        expect(
          await queries.getDayProgress(planId, day),
          DailyProgress(
            day: day,
            seconds: 0,
            verses: 1,
            goal: DailyGoal(GoalType.verses, 5),
            goalReached: false,
          ),
        );
      },
    );

    test('ignores a verse already read in this session', () async {
      final planId = await createPlan();
      final day = dayOnly(DateTime.now());
      final session = await insertSession(
        planId: planId,
        start: day.add(const Duration(hours: 9)),
      );
      final firstAt = day.add(const Duration(hours: 9, minutes: 1));
      final secondAt = day.add(const Duration(hours: 9, minutes: 2));

      await sessionService.setVerseRead(
        session.id!,
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
        at: firstAt,
      );
      final sessionAfterFirst = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(session.id!),
      ))!;
      final logsAfterFirst = await logsForSession(session.id!);
      final statsAfterFirst = await bookStats(planId);
      final summaryAfterFirst = await queries.getDayProgress(planId, day);

      // A later timestamp must not update session timing; extendSession/
      // endSession own that.
      final result = await sessionService.setVerseRead(
        session.id!,
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
        at: secondAt,
      );

      expect(result, isNull);
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(session.id!),
        ),
        sessionAfterFirst,
      );
      expect(await logsForSession(session.id!), logsAfterFirst);
      expect(await bookStats(planId), statsAfterFirst);
      expect(await queries.getDayProgress(planId, day), summaryAfterFirst);
    });

    test('unmarks a verse only for the current session', () async {
      final planId = await createPlan();
      final day = dayOnly(DateTime.now());
      final first = await insertSession(
        planId: planId,
        start: day.add(const Duration(hours: 9)),
      );
      final second = await insertSession(
        planId: planId,
        start: day.add(const Duration(hours: 10)),
      );
      final firstAt = day.add(const Duration(hours: 9, minutes: 1));
      final secondAt = day.add(const Duration(hours: 10, minutes: 1));
      final unmarkAt = day.add(const Duration(hours: 10, minutes: 2));

      await sessionService.setVerseRead(
        first.id!,
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
        at: firstAt,
      );
      await sessionService.setVerseRead(
        second.id!,
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
        at: secondAt,
      );
      final secondBeforeUnmark = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(second.id!),
      ))!;
      final firstLogs = await logsForSession(first.id!);

      final result = await sessionService.setVerseRead(
        second.id!,
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: false,
        at: unmarkAt,
      );

      expect(result, isNull);
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(second.id!),
        ),
        secondBeforeUnmark.copyWith(verses: 0),
      );
      expect(await logsForSession(first.id!), firstLogs);
      expect(await logsForSession(second.id!), isEmpty);
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.verseState.getReadCount(planId, 63, 1, 1),
        ),
        1,
      );
      expect((await bookStats(planId))[63], (totalVerses: 13, versesRead: 1));
      expect(
        await queries.getDayProgress(planId, day),
        DailyProgress(
          day: day,
          seconds: 0,
          verses: 1,
          goal: DailyGoal(GoalType.verses, 5),
          goalReached: false,
        ),
      );
    });

    test('leaves records unchanged when unmarking a verse not marked this '
        'session', () async {
      final planId = await createPlan();
      final day = dayOnly(DateTime.now());
      final first = await insertSession(
        planId: planId,
        start: day.add(const Duration(hours: 9)),
      );
      final second = await insertSession(
        planId: planId,
        start: day.add(const Duration(hours: 10)),
      );
      final firstAt = day.add(const Duration(hours: 9, minutes: 1));
      final unmarkAt = day.add(const Duration(hours: 10, minutes: 1));

      await sessionService.setVerseRead(
        first.id!,
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
        at: firstAt,
      );
      final secondBefore = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(second.id!),
      ))!;
      final logsBefore = await logsForSession(second.id!);
      final statsBefore = await bookStats(planId);
      final summaryBefore = await queries.getDayProgress(planId, day);

      final result = await sessionService.setVerseRead(
        second.id!,
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: false,
        at: unmarkAt,
      );

      expect(result, isNull);
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(second.id!),
        ),
        secondBefore,
      );
      expect(await logsForSession(second.id!), logsBefore);
      expect(await bookStats(planId), statsBefore);
      expect(await queries.getDayProgress(planId, day), summaryBefore);
    });

    test('ignores a book that is not part of the plan', () async {
      final planId = await createPlan();
      final day = dayOnly(DateTime.now());
      final session = await insertSession(
        planId: planId,
        start: day.add(const Duration(hours: 9)),
      );
      final before = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(session.id!),
      ))!;
      final statsBefore = await bookStats(planId);

      final result = await sessionService.setVerseRead(
        session.id!,
        bookId: 64,
        chapter: 1,
        verse: 1,
        read: true,
        at: day.add(const Duration(hours: 9, minutes: 1)),
      );

      expect(result, isNull);
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(session.id!),
        ),
        before,
      );
      expect(await logsForSession(session.id!), isEmpty);
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.verseState.getReadCount(planId, 64, 1, 1),
        ),
        isNull,
      );
      expect(await bookStats(planId), statsBefore);
      expect((await queries.getDayProgress(planId, day)).hasSummary, isFalse);
    });

    test(
      'reports completion of a book with the next resume position',
      () async {
        final planId = await createPlan(bookIds: [63, 64]);
        final day = dayOnly(DateTime.now());
        final session = await insertSession(
          planId: planId,
          start: day.add(const Duration(hours: 9)),
        );
        final before = (await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(session.id!),
        ))!;
        final at = day.add(const Duration(hours: 9, minutes: 30));

        BookCompletedEvent? result;
        for (var verse = 1; verse <= 13; verse++) {
          result = await sessionService.setVerseRead(
            session.id!,
            bookId: 63,
            chapter: 1,
            verse: verse,
            read: true,
            at: at,
          );
        }

        final event = result!;
        expect(event.completedBookId, 63);
        expect(event.nextBookId, 64);
        expect(
          event.resumePosition,
          const Reference(bookId: 64, chapter: 1, verse: 1),
        );

        expect(
          await ReadingPlanUnitOfWork.run(
            database,
            (uow) => uow.session.getById(session.id!),
          ),
          before.copyWith(verses: 13),
        );
        final logs = await logsForSession(session.id!);
        expect(logs, [
          for (var i = 0; i < logs.length; i++)
            {
              'id': logs[i]['id'],
              'rs_session_id': session.id!,
              'reading_plan_id': planId,
              'book_id': 63,
              'chapter': 1,
              'verse': i + 1,
              'date_time': at.toIso8601String(),
            },
        ]);
        final stats = await bookStats(planId);
        expect(stats[63], (totalVerses: 13, versesRead: 13));
        expect(stats[64], (totalVerses: 15, versesRead: 0));
        expect(
          await queries.getDayProgress(planId, day),
          DailyProgress(
            day: day,
            seconds: 0,
            verses: 13,
            goal: DailyGoal(GoalType.verses, 5),
            goalReached: true,
          ),
        );
      },
    );

    test(
      'reports completion of the final book without a next position',
      () async {
        final planId = await createPlan();
        final day = dayOnly(DateTime.now());
        final session = await insertSession(
          planId: planId,
          start: day.add(const Duration(hours: 9)),
        );
        final at = day.add(const Duration(hours: 9, minutes: 30));

        BookCompletedEvent? result;
        for (var verse = 1; verse <= 13; verse++) {
          result = await sessionService.setVerseRead(
            session.id!,
            bookId: 63,
            chapter: 1,
            verse: verse,
            read: true,
            at: at,
          );
        }

        final event = result!;
        expect(event.completedBookId, 63);
        expect(event.nextBookId, isNull);
        expect(event.resumePosition, isNull);
      },
    );

    test('throws for a missing session', () async {
      final sessionsBefore = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.exportAll(),
      );

      await expectLater(
        sessionService.setVerseRead(
          999999,
          bookId: 63,
          chapter: 1,
          verse: 1,
          read: true,
        ),
        throwsA(_notFoundError('Reading session not found: 999999')),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.exportAll(),
        ),
        sessionsBefore,
      );
    });

    test('throws for a stale session without changing it', () async {
      final planId = await createPlan();
      final today = dayOnly(DateTime.now());
      final yesterday = today.subtract(const Duration(days: 1));
      final session = await insertSession(
        planId: planId,
        start: yesterday.add(const Duration(hours: 9)),
      );
      final before = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(session.id!),
      ))!;

      await expectLater(
        sessionService.setVerseRead(
          session.id!,
          bookId: 63,
          chapter: 1,
          verse: 1,
          read: true,
          at: today.add(const Duration(hours: 9)),
        ),
        throwsA(_staleSessionError()),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(session.id!),
        ),
        before,
      );
      expect(await logsForSession(session.id!), isEmpty);
    });
  });

  group('extendSession', () {
    test('extends the session and refreshes the day summary', () async {
      final planId = await createPlan();
      final day = dayOnly(DateTime.now());
      final session = await insertSession(
        planId: planId,
        start: day.add(const Duration(hours: 9)),
        readSeconds: 120,
        verses: 2,
      );
      final before = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(session.id!),
      ))!;
      final firstAt = day.add(const Duration(hours: 9, minutes: 5));
      final secondAt = day.add(const Duration(hours: 9, minutes: 10));
      final statsBefore = await bookStats(planId);

      await sessionService.extendSession(
        session.id!,
        readSeconds: 300,
        at: firstAt,
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(session.id!),
        ),
        before.copyWith(endTime: firstAt, readSeconds: 300),
      );
      expect(
        await queries.getDayProgress(planId, day),
        DailyProgress(
          day: day,
          seconds: 300,
          verses: 2,
          goal: DailyGoal(GoalType.verses, 5),
          goalReached: false,
        ),
      );

      await sessionService.extendSession(
        session.id!,
        readSeconds: 200,
        at: secondAt,
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(session.id!),
        ),
        before.copyWith(endTime: secondAt, readSeconds: 300),
      );
      expect(
        await queries.getDayProgress(planId, day),
        DailyProgress(
          day: day,
          seconds: 300,
          verses: 2,
          goal: DailyGoal(GoalType.verses, 5),
          goalReached: false,
        ),
      );
      expect(await logsForSession(session.id!), isEmpty);
      expect(await bookStats(planId), statsBefore);
    });

    test('throws for a missing session', () async {
      final sessionsBefore = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.exportAll(),
      );

      await expectLater(
        sessionService.extendSession(999999, readSeconds: 60),
        throwsA(_notFoundError('Reading session not found: 999999')),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.exportAll(),
        ),
        sessionsBefore,
      );
    });

    test('throws for a stale session without changing it', () async {
      final planId = await createPlan();
      final today = dayOnly(DateTime.now());
      final yesterday = today.subtract(const Duration(days: 1));
      final session = await insertSession(
        planId: planId,
        start: yesterday.add(const Duration(hours: 9)),
        readSeconds: 120,
      );
      final before = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(session.id!),
      ))!;

      await expectLater(
        sessionService.extendSession(
          session.id!,
          readSeconds: 300,
          at: today.add(const Duration(hours: 9)),
        ),
        throwsA(_staleSessionError()),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(session.id!),
        ),
        before,
      );
      expect(
        (await queries.getDayProgress(planId, yesterday)).hasSummary,
        isFalse,
      );
    });
  });

  group('rolloverSession', () {
    test('closes the old day and opens the new day session', () async {
      final planId = await createPlan();
      final today = dayOnly(DateTime.now());
      final oldDay = today.subtract(const Duration(days: 1));
      final start = oldDay.add(const Duration(hours: 9));
      final old = await insertSession(
        planId: planId,
        start: start,
        readSeconds: 300,
        verses: 2,
      );
      final logAt = start.add(const Duration(minutes: 1));
      final oldLog = await insertLog(old, at: logAt);
      await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.verseState.markRead(planId, 63, 1, 1, timestamp: logAt),
      );
      await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.daySummary.upsert(planId, oldDay),
      );
      final oldBefore = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(old.id!),
      ))!;
      final oldLogs = await logsForSession(old.id!);
      final statsBefore = await bookStats(planId);
      final at = today.add(const Duration(hours: 8));

      final newSessionId = (await sessionService.rolloverSession(
        old.id!,
        at: at,
        oldReadSeconds: 600,
        newReadSeconds: 120,
      ))!;

      final closedEnd = oldDay.add(const Duration(days: 1, seconds: -1));
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(old.id!),
        ),
        oldBefore.copyWith(endTime: closedEnd, readSeconds: 600),
      );
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(newSessionId),
        ),
        Session(
          id: newSessionId,
          rsDate: today,
          startTime: today,
          endTime: at,
          readSeconds: 120,
          verses: 0,
          readingPlanId: planId,
          isManual: false,
        ),
      );
      expect(
        await queries.getDayProgress(planId, oldDay),
        DailyProgress(
          day: oldDay,
          seconds: 600,
          verses: 2,
          goal: DailyGoal(GoalType.verses, 5),
          goalReached: false,
        ),
      );
      expect(
        await queries.getDayProgress(planId, today),
        DailyProgress(
          day: today,
          seconds: 120,
          verses: 0,
          goal: DailyGoal(GoalType.verses, 5),
          goalReached: false,
        ),
      );
      expect(await logsForSession(old.id!), oldLogs);
      expect(oldLogs, [oldLog]);
      expect(await logsForSession(newSessionId), isEmpty);
      expect(await bookStats(planId), statsBefore);
    });

    test('handles a session left open across multiple days', () async {
      final planId = await createPlan();
      final today = dayOnly(DateTime.now());
      final oldDay = today.subtract(const Duration(days: 3));
      final old = await insertSession(
        planId: planId,
        start: oldDay.add(const Duration(hours: 9)),
        readSeconds: 300,
        verses: 2,
      );
      await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.daySummary.upsert(planId, oldDay),
      );
      final oldBefore = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(old.id!),
      ))!;
      final at = today.add(const Duration(hours: 8));

      final newSessionId = (await sessionService.rolloverSession(
        old.id!,
        at: at,
        oldReadSeconds: 600,
        newReadSeconds: 120,
      ))!;

      // The old session closes at the end of its own day, not at `at`.
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(old.id!),
        ),
        oldBefore.copyWith(
          endTime: oldDay.add(const Duration(days: 1, seconds: -1)),
          readSeconds: 600,
        ),
      );

      // The new session starts at midnight of the rollover day, while its
      // end time is the actual rollover moment.
      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(newSessionId),
        ),
        Session(
          id: newSessionId,
          rsDate: today,
          startTime: today,
          endTime: at,
          readSeconds: 120,
          verses: 0,
          readingPlanId: planId,
          isManual: false,
        ),
      );

      expect(
        await queries.getDayProgress(planId, oldDay),
        DailyProgress(
          day: oldDay,
          seconds: 600,
          verses: 2,
          goal: DailyGoal(GoalType.verses, 5),
          goalReached: false,
        ),
      );
      expect(
        await queries.getDayProgress(planId, today),
        DailyProgress(
          day: today,
          seconds: 120,
          verses: 0,
          goal: DailyGoal(GoalType.verses, 5),
          goalReached: false,
        ),
      );

      // The skipped days have no sessions or summaries created for them.
      for (final skippedDay in [
        oldDay.add(const Duration(days: 1)),
        oldDay.add(const Duration(days: 2)),
      ]) {
        expect(
          (await queries.getDayActivity(planId, skippedDay)).sessions,
          isEmpty,
        );
        expect(
          (await queries.getDayProgress(planId, skippedDay)).hasSummary,
          isFalse,
        );
      }
    });

    test(
      'preserves the old day goal snapshot and uses the current goal',
      () async {
        final planId = await createPlan();
        final today = dayOnly(DateTime.now());
        final oldDay = today.subtract(const Duration(days: 1));
        final old = await insertSession(
          planId: planId,
          start: oldDay.add(const Duration(hours: 9)),
          readSeconds: 300,
          verses: 2,
        );
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.daySummary.upsert(planId, oldDay),
        );

        await planService.saveReadingPlan(
          planId: planId,
          planName: 'Test Plan',
          goalType: GoalType.minutes,
          goalValue: 20,
          bookIds: [63],
        );

        final newSessionId = (await sessionService.rolloverSession(
          old.id!,
          at: today.add(const Duration(hours: 8)),
          oldReadSeconds: 600,
          newReadSeconds: 120,
        ))!;

        expect(
          await queries.getDayProgress(planId, oldDay),
          DailyProgress(
            day: oldDay,
            seconds: 600,
            verses: 2,
            goal: DailyGoal(GoalType.verses, 5),
            goalReached: false,
          ),
        );
        expect(
          await queries.getDayProgress(planId, today),
          DailyProgress(
            day: today,
            seconds: 120,
            verses: 0,
            goal: DailyGoal(GoalType.minutes, 20),
            goalReached: false,
          ),
        );
        expect(
          await ReadingPlanUnitOfWork.run(
            database,
            (uow) => uow.session.getById(newSessionId),
          ),
          Session(
            id: newSessionId,
            rsDate: today,
            startTime: today,
            endTime: today.add(const Duration(hours: 8)),
            readSeconds: 120,
            verses: 0,
            readingPlanId: planId,
            isManual: false,
          ),
        );
      },
    );

    test('does not create a new day summary when the new session has no read '
        'time', () async {
      final planId = await createPlan();
      final today = dayOnly(DateTime.now());
      final oldDay = today.subtract(const Duration(days: 1));
      final old = await insertSession(
        planId: planId,
        start: oldDay.add(const Duration(hours: 9)),
        readSeconds: 300,
        verses: 2,
      );
      await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.daySummary.upsert(planId, oldDay),
      );

      final newSessionId = (await sessionService.rolloverSession(
        old.id!,
        at: today.add(const Duration(hours: 8)),
        oldReadSeconds: 300,
        newReadSeconds: 0,
      ))!;

      expect(
        (await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(newSessionId),
        ))!.readSeconds,
        0,
      );
      expect((await queries.getDayProgress(planId, today)).hasSummary, isFalse);
      expect(
        await queries.getDayProgress(planId, oldDay),
        DailyProgress(
          day: oldDay,
          seconds: 300,
          verses: 2,
          goal: DailyGoal(GoalType.verses, 5),
          goalReached: false,
        ),
      );
    });

    test('rejects rolling over on the same day', () async {
      final planId = await createPlan();
      final day = dayOnly(DateTime.now());
      final session = await insertSession(
        planId: planId,
        start: day.add(const Duration(hours: 9)),
      );
      final before = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(session.id!),
      ))!;

      await expectLater(
        sessionService.rolloverSession(
          session.id!,
          at: day.add(const Duration(hours: 12)),
          oldReadSeconds: 0,
          newReadSeconds: 0,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('is already on'),
          ),
        ),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(session.id!),
        ),
        before,
      );
      expect((await queries.getDayProgress(planId, day)).hasSummary, isFalse);
    });

    test('rejects rolling back to an earlier day', () async {
      final planId = await createPlan();
      final today = dayOnly(DateTime.now());
      final session = await insertSession(
        planId: planId,
        start: today.add(const Duration(hours: 9)),
      );
      final before = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(session.id!),
      ))!;

      await expectLater(
        sessionService.rolloverSession(
          session.id!,
          at: today.subtract(const Duration(days: 1)),
          oldReadSeconds: 0,
          newReadSeconds: 0,
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('Cannot roll session'),
          ),
        ),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(session.id!),
        ),
        before,
      );
    });

    test('throws for a missing session', () async {
      final sessionsBefore = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.exportAll(),
      );

      await expectLater(
        sessionService.rolloverSession(
          999999,
          at: dayOnly(DateTime.now()),
          oldReadSeconds: 0,
          newReadSeconds: 0,
        ),
        throwsA(_notFoundError('Reading session not found: 999999')),
      );

      expect(
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.exportAll(),
        ),
        sessionsBefore,
      );
    });
  });
}
