import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/reading_plans/reading_plan_service.dart';
import 'package:gbt/domains/reading_plans/reading_plan_read_models.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';
import 'package:gbt/domains/reading_plans/session_repository.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/domains/reading_plans/reading_plan_unit_of_work.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fixtures/reading_plan_test_stack.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReadingPlanTestStack stack;
  late ReadingPlanDatabase rsDb;
  late ReadingPlanService planService;
  late ReadingSessionViewModel viewModel;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    stack = await ReadingPlanTestStack.create();
    rsDb = stack.database;
    planService = stack.planService;
    viewModel = stack.sessionViewModel;
  });

  tearDown(() async {
    await viewModel.endSession();
    await stack.dispose();
  });

  Future<DailyProgress> summaryFor(int planId, DateTime date) async {
    final summary = await stack.queries.getDayProgress(planId, date);
    expect(summary.hasSummary, isTrue);
    return summary;
  }

  group('kill-resilient persistence', () {
    test('ending a session without marking verses keeps the session', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Empty Session Test',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [63],
      );

      await viewModel.startSession(planId);
      await Future<void>.delayed(const Duration(seconds: 1));
      await viewModel.endSession();

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final sessions = (await stack.queries.getDayActivity(
        planId,
        today,
      )).sessions;
      expect(sessions, hasLength(1));
      expect(sessions.single.verses, 0);
      expect(sessions.single.endTime, isNotNull);

      final summary = await summaryFor(planId, today);
      expect(summary.verses, 0);
    });

    test(
      'a killed session still carries its marks and heartbeated duration',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Kill Test',
          goalType: GoalType.verses,
          goalValue: 10,
          bookIds: [63],
        );

        await viewModel.startSession(planId);
        await viewModel.setVerseRead(
          bookId: 63,
          chapter: 1,
          verse: 1,
          read: true,
        );

        await Future<void>.delayed(const Duration(seconds: 2));
        await viewModel.setVerseRead(
          bookId: 63,
          chapter: 1,
          verse: 2,
          read: true,
        );
        await viewModel.setVerseRead(
          bookId: 63,
          chapter: 1,
          verse: 3,
          read: true,
        );

        // Marks no longer persist session timing; flush it the way the
        // heartbeat/lifecycle pause does.
        await viewModel.pauseTimer();

        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final killedSessions = (await stack.queries.getDayActivity(
          planId,
          today,
        )).sessions;
        expect(killedSessions, hasLength(1));
        expect(killedSessions.single.verses, 3);
        expect(killedSessions.single.endTime, isNotNull);
        expect(
          killedSessions.single.endTime!.isAfter(
            killedSessions.single.startTime,
          ),
          isTrue,
        );

        final summary = await summaryFor(planId, today);
        expect(summary.verses, 3);
        expect(summary.seconds, greaterThanOrEqualTo(1));

        expect(
          killedSessions.fold<int>(0, (sum, session) => sum + session.verses),
          3,
        );
        expect(
          killedSessions.fold<int>(
            0,
            (sum, session) => sum + session.readSeconds,
          ),
          greaterThanOrEqualTo(1),
        );
      },
    );

    test(
      'mid-day goal change applies to today (including un-reaching) while past days stay frozen',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Goal Change Test',
          goalType: GoalType.verses,
          goalValue: 3,
          bookIds: [63],
        );

        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final yesterday = today.subtract(const Duration(days: 1));
        await ReadingPlanUnitOfWork.run(
          rsDb,
          (uow) => uow.session.commit(
            Session(
              rsDate: yesterday,
              startTime: yesterday.add(const Duration(hours: 9)),
              endTime: yesterday.add(const Duration(hours: 9, minutes: 5)),
              readSeconds: 300,
              verses: 5,
              readingPlanId: planId,
            ),
          ),
        );
        await ReadingPlanUnitOfWork.run(
          rsDb,
          (uow) => uow.daySummary.upsert(planId, yesterday),
        );
        expect((await summaryFor(planId, yesterday)).goalReached, isTrue);

        await viewModel.startSession(planId);
        for (int v = 1; v <= 3; v++) {
          await viewModel.setVerseRead(
            bookId: 63,
            chapter: 1,
            verse: v,
            read: true,
          );
        }
        expect((await summaryFor(planId, today)).goalReached, isTrue);

        await planService.saveReadingPlan(
          planId: planId,
          planName: 'Goal Change Test',
          goalType: GoalType.verses,
          goalValue: 10,
          bookIds: [63],
        );

        await viewModel.setVerseRead(
          bookId: 63,
          chapter: 1,
          verse: 4,
          read: true,
        );

        final todaysSummary = await summaryFor(planId, today);
        expect(todaysSummary.goalReached, isFalse);
        expect(todaysSummary.goal!.value, 10);
        expect(todaysSummary.verses, 4);

        final pastSummary = await summaryFor(planId, yesterday);
        expect(pastSummary.goalReached, isTrue);
        expect(pastSummary.goal!.value, 3);
        expect(pastSummary.verses, 5);
      },
    );

    test(
      'idle heartbeat refreshes the session and summary without marks',
      () async {
        final previousInterval = ReadingSessionViewModel.heartbeatInterval;
        ReadingSessionViewModel.heartbeatInterval = const Duration(seconds: 1);
        addTearDown(() {
          ReadingSessionViewModel.heartbeatInterval = previousInterval;
        });

        final planId = await planService.saveReadingPlan(
          planName: 'Idle Flush Test',
          goalType: GoalType.verses,
          goalValue: 10,
          bookIds: [63],
        );

        await viewModel.startSession(planId);
        await viewModel.setVerseRead(
          bookId: 63,
          chapter: 1,
          verse: 1,
          read: true,
        );

        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final endBefore = (await stack.queries.getDayActivity(
          planId,
          today,
        )).sessions.single.endTime;
        final secondsBefore = (await summaryFor(planId, today)).seconds;

        await Future<void>.delayed(const Duration(milliseconds: 2500));

        final endAfter = (await stack.queries.getDayActivity(
          planId,
          today,
        )).sessions.single.endTime;
        final secondsAfter = (await summaryFor(planId, today)).seconds;

        expect(endAfter!.isAfter(endBefore!), isTrue);
        expect(secondsAfter, greaterThan(secondsBefore));
      },
    );

    test(
      'pausing the timer excludes background time from the read duration',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Pause Test',
          goalType: GoalType.verses,
          goalValue: 10,
          bookIds: [63],
        );

        await viewModel.startSession(planId);
        await Future<void>.delayed(const Duration(seconds: 2));

        await viewModel.pauseTimer();
        final pausedSeconds = viewModel.sessionSeconds.value;
        expect(pausedSeconds, greaterThanOrEqualTo(1));

        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final pausedSession = (await stack.queries.getDayActivity(
          planId,
          today,
        )).sessions.single;
        expect(pausedSession.readSeconds, greaterThanOrEqualTo(1));

        // No time is accumulated while the app is backgrounded.
        await Future<void>.delayed(const Duration(seconds: 3));
        expect(viewModel.sessionSeconds.value, pausedSeconds);

        viewModel.resumeTimer();
        await Future<void>.delayed(const Duration(seconds: 2));
        await viewModel.endSession();

        final endedSession = (await stack.queries.getDayActivity(
          planId,
          today,
        )).sessions.single;
        expect(
          endedSession.readSeconds,
          inInclusiveRange(pausedSeconds + 1, pausedSeconds + 3),
        );

        // The wall-clock span still includes the paused gap, but the stored
        // read duration does not.
        final wallClockSeconds = endedSession.endTime!
            .difference(endedSession.startTime)
            .inSeconds;
        expect(
          wallClockSeconds,
          greaterThanOrEqualTo(endedSession.readSeconds + 2),
        );
      },
    );

    test("today's calendar cell updates during a live session", () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Live Cell Test',
        goalType: GoalType.verses,
        goalValue: 5,
        bookIds: [63],
      );

      final now = DateTime.now();
      final month = DateTime(now.year, now.month);

      final before = await stack.queries.getMonthDayProgress(planId, month);
      expect(before.containsKey(now.day), isFalse);

      await viewModel.startSession(planId);
      await viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
      );

      final after = await stack.queries.getMonthDayProgress(planId, month);
      final todayCell = after[now.day]!;
      expect(todayCell.verses, 1);
      expect(todayCell.goalReached, isFalse);
    });
  });
}
