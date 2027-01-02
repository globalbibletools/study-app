import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';
import 'package:gbt/domains/reading_plans/session_log_repository.dart';
import 'package:gbt/domains/reading_plans/session_repository.dart';
import 'package:gbt/domains/reading_plans/model.dart';
import 'package:gbt/domains/reading_plans/reading_plan_service.dart';
import 'package:gbt/domains/reading_plans/reading_session_service.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/reading_plans/reading_plan_unit_of_work.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fixtures/reading_plan_test_stack.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReadingPlanTestStack stack;
  late ReadingPlanDatabase database;
  late ReadingPlanService planService;
  late List<Reference> navigatedReferences;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    stack = await ReadingPlanTestStack.create();
    database = stack.database;
    planService = stack.planService;
    navigatedReferences = [];
  });

  tearDown(() => stack.dispose());

  ReadingSessionViewModel newViewModel({bool attachNavigation = true}) {
    final viewModel = ReadingSessionViewModel();
    if (attachNavigation) {
      viewModel.attachNavigationTarget(navigatedReferences.add);
    }
    return viewModel;
  }

  DateTime today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  Future<void> seedDayProgress(
    int planId, {
    required int verses,
    required int seconds,
  }) async {
    final day = today();
    final start = DateTime(day.year, day.month, day.day, 9);

    await ReadingPlanUnitOfWork.run(
      database,
      (uow) => uow.session.commit(
        Session(
          rsDate: day,
          startTime: start,
          endTime: start.add(Duration(seconds: seconds)),
          readSeconds: seconds,
          verses: verses,
          readingPlanId: planId,
        ),
      ),
    );
    await ReadingPlanUnitOfWork.run(
      database,
      (uow) => uow.daySummary.upsert(planId, day),
    );
  }

  Future<void> waitFor(bool Function() condition) async {
    final deadline = DateTime.now().add(const Duration(seconds: 2));
    while (!condition()) {
      if (DateTime.now().isAfter(deadline)) {
        fail('Timed out waiting for condition');
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  group('initial state', () {
    test('starts empty and toggles HUD visibility', () async {
      final viewModel = newViewModel();
      addTearDown(viewModel.dispose);

      expect(viewModel.planConfig, isNull);
      expect(viewModel.sessionRuntime, isNull);
      expect(viewModel.hasActiveSession, isFalse);
      expect(viewModel.sessionId, isNull);
      expect(viewModel.nextResumePosition, isNull);
      expect(viewModel.readingPlanBooks, isNull);
      expect(viewModel.hudVisible, isFalse);
      expect(viewModel.secondsToday.value, 0);
      expect(viewModel.sessionSeconds.value, 0);
      expect(viewModel.goalReached.isBroadcast, isTrue);
      expect(viewModel.bookCompleted.isBroadcast, isTrue);

      var notifications = 0;
      viewModel.addListener(() => notifications++);

      viewModel.toggleDisplayGoalProgress();
      expect(viewModel.hudVisible, isTrue);
      expect(notifications, 1);

      viewModel.toggleDisplayGoalProgress();
      expect(viewModel.hudVisible, isFalse);
      expect(notifications, 2);
    });
  });

  group('session lifecycle', () {
    test('starts a session from a plan id and clears it on end', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Session State Test',
        goalType: GoalType.minutes,
        goalValue: 20,
        bookIds: [19],
      );

      final viewModel = newViewModel();

      expect(viewModel.planConfig, isNull);
      expect(viewModel.hasActiveSession, isFalse);

      await viewModel.startSession(planId);

      expect(viewModel.hasActiveSession, isTrue);
      expect(viewModel.planConfig?.planId, planId);
      expect(viewModel.planConfig?.dailyGoal.type, GoalType.minutes);
      expect(viewModel.planConfig?.dailyGoal.value, 20);
      expect(viewModel.readingPlanBooks, {19});
      expect(viewModel.sessionRuntime, isNotNull);
      expect(viewModel.sessionRuntime?.sessionId, viewModel.sessionId);
      expect(viewModel.sessionRuntime?.planId, planId);
      expect(viewModel.hudVisible, isTrue);
      expect(viewModel.secondsToday.value, 0);
      expect(viewModel.sessionSeconds.value, 0);
      expect(navigatedReferences, [
        const Reference(bookId: 19, chapter: 1, verse: 1),
      ]);

      await viewModel.endSession();

      expect(viewModel.planConfig, isNull);
      expect(viewModel.sessionRuntime, isNull);
      expect(viewModel.hasActiveSession, isFalse);
      expect(viewModel.sessionId, isNull);
      expect(viewModel.readingPlanBooks, isNull);
      expect(viewModel.nextResumePosition, isNull);
      expect(viewModel.hudVisible, isFalse);
      expect(viewModel.secondsToday.value, 0);
      expect(viewModel.sessionSeconds.value, 0);

      viewModel.dispose();
    });

    test('dispatches lifecycle changes through the command queue', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Lifecycle Test',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [63],
      );

      final viewModel = newViewModel();
      await viewModel.startSession(planId);

      viewModel.didChangeAppLifecycleState(AppLifecycleState.inactive);
      viewModel.didChangeAppLifecycleState(AppLifecycleState.paused);
      viewModel.didChangeAppLifecycleState(AppLifecycleState.hidden);
      viewModel.didChangeAppLifecycleState(AppLifecycleState.detached);
      viewModel.didChangeAppLifecycleState(AppLifecycleState.resumed);

      await viewModel.endSession();

      expect(viewModel.hasActiveSession, isFalse);

      viewModel.dispose();
    });

    test('initializes progress from the stored day', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Stored Progress Test',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [63],
      );
      await seedDayProgress(planId, verses: 3, seconds: 90);

      final viewModel = newViewModel();
      await viewModel.startSession(planId);

      expect(viewModel.sessionRuntime?.versesToday, 3);
      expect(viewModel.sessionRuntime?.goalAlreadyReachedToday, isFalse);
      expect(viewModel.secondsToday.value, 90);
      expect(viewModel.sessionSeconds.value, 0);

      await viewModel.endSession();
      viewModel.dispose();
    });

    test('throws when starting a session for an unknown plan', () async {
      final viewModel = newViewModel();

      await expectLater(
        viewModel.startSession(999),
        throwsA(isA<StateError>()),
      );
      expect(viewModel.hasActiveSession, isFalse);
      expect(navigatedReferences, isEmpty);

      viewModel.dispose();
    });

    test('starts a session without an attached navigation target', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'No Target Test',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [63],
      );
      final viewModel = newViewModel(attachNavigation: false);

      await viewModel.startSession(planId);

      expect(viewModel.hasActiveSession, isTrue);
      expect(navigatedReferences, isEmpty);

      await viewModel.endSession();
      viewModel.dispose();
    });

    test('ends the active session before starting a new one', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Restart Test',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [63],
      );

      final viewModel = newViewModel();

      await viewModel.startSession(planId);
      final firstSessionId = viewModel.sessionId;

      await viewModel.startSession(planId);
      final secondSessionId = viewModel.sessionId;

      expect(firstSessionId, isNotNull);
      expect(secondSessionId, isNotNull);
      expect(secondSessionId, isNot(firstSessionId));

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final sessions = (await stack.queries.getDayActivity(
        planId,
        today,
      )).sessions;
      expect(sessions, hasLength(2));
      expect(
        sessions
            .firstWhere((session) => session.sessionId == firstSessionId)
            .endTime,
        isNotNull,
      );

      viewModel.dispose();
    });

    test('navigates to the plan resume reference', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Resume Navigation Test',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [19],
      );
      await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.verseState.markRead(planId, 19, 1, 1),
      );

      final now = DateTime.now();
      final session = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.commit(
          Session(
            rsDate: DateTime(now.year, now.month, now.day),
            startTime: now,
            endTime: now,
            verses: 1,
            readingPlanId: planId,
          ),
        ),
      );
      await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.sessionLog.append(
          SessionLogEntry(
            sessionId: session.id!,
            bookId: 19,
            chapter: 1,
            verse: 1,
            dateTime: now,
            readingPlanId: planId,
          ),
        ),
      );

      final viewModel = newViewModel();
      await viewModel.startSession(planId);

      expect(navigatedReferences, [
        const Reference(bookId: 19, chapter: 1, verse: 2),
      ]);

      viewModel.dispose();
    });
  });

  group('verse state', () {
    test('marks and unmarks a verse', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Verse State Test',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [63],
      );

      final viewModel = newViewModel();
      await viewModel.startSession(planId);

      await viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
      );

      var chapterStates = await viewModel.getVerseReadStates(63, 1);
      expect(chapterStates[1]!.readCount, 1);
      expect(chapterStates[1]!.readThisSession, isTrue);
      expect(chapterStates[2]!.readCount, 0);
      expect(chapterStates[2]!.readThisSession, isFalse);
      expect(viewModel.sessionRuntime?.versesToday, 1);

      var session = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(viewModel.sessionId!),
      ))!;
      expect(session.verses, 1);

      await viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: false,
      );

      expect(viewModel.sessionRuntime?.versesToday, 0);
      session = (await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(viewModel.sessionId!),
      ))!;
      expect(session.verses, 0);
      chapterStates = await viewModel.getVerseReadStates(63, 1);
      expect(chapterStates[1]!.readCount, 0);
      expect(chapterStates[1]!.readThisSession, isFalse);

      viewModel.dispose();
    });

    test('does nothing without an active session', () async {
      final viewModel = newViewModel();
      addTearDown(viewModel.dispose);

      await viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
      );
      expect(await viewModel.getVerseReadStates(63, 1), isEmpty);
      expect(viewModel.sessionRuntime, isNull);

      await viewModel.endSession();
      await viewModel.pauseTimer();
      await viewModel.resumeTimer();
      await viewModel.resetForDatabaseRestore();
      expect(viewModel.hasActiveSession, isFalse);
    });

    test('ignores verses outside the plan books', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Outside Plan Test',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [63],
      );

      final viewModel = newViewModel();
      await viewModel.startSession(planId);

      var completionCount = 0;
      final subscription = viewModel.bookCompleted.listen((_) {
        completionCount++;
      });
      addTearDown(subscription.cancel);

      await viewModel.setVerseRead(
        bookId: 64,
        chapter: 1,
        verse: 1,
        read: true,
      );
      await Future<void>.delayed(Duration.zero);

      expect(await viewModel.getVerseReadStates(64, 1), isEmpty);
      expect(completionCount, 0);
      expect(viewModel.sessionRuntime?.versesToday, 0);
      final session = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(viewModel.sessionId!),
      );
      expect(session!.verses, 0);

      viewModel.dispose();
    });

    test('does not notify when a repeated mark changes nothing', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Repeated Mark Test',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [63],
      );

      final viewModel = newViewModel();
      await viewModel.startSession(planId);
      await viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
      );

      var notifications = 0;
      viewModel.addListener(() => notifications++);

      await viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
      );
      await Future<void>.delayed(Duration.zero);

      expect(notifications, 0);
      expect(viewModel.sessionRuntime?.versesToday, 1);

      viewModel.dispose();
    });

    test('resetForDatabaseRestore clears all presentation state', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Reset Presentation Test',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [63],
      );

      final viewModel = newViewModel();
      await viewModel.startSession(planId);
      await viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
      );

      await viewModel.resetForDatabaseRestore();

      expect(viewModel.planConfig, isNull);
      expect(viewModel.sessionRuntime, isNull);
      expect(viewModel.hasActiveSession, isFalse);
      expect(viewModel.sessionId, isNull);
      expect(viewModel.readingPlanBooks, isNull);
      expect(viewModel.nextResumePosition, isNull);
      expect(viewModel.hudVisible, isFalse);
      expect(viewModel.secondsToday.value, 0);
      expect(viewModel.sessionSeconds.value, 0);
      expect(await viewModel.getVerseReadStates(63, 1), isEmpty);

      viewModel.dispose();
    });
  });

  group('chapter view models', () {
    test(
      'returns null without an active session or outside plan books',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Chapter Lookup Test',
          goalType: GoalType.verses,
          goalValue: 10,
          bookIds: [63],
        );

        final viewModel = newViewModel();
        addTearDown(viewModel.dispose);

        expect(viewModel.chapterViewModel(63, 1), isNull);

        await viewModel.startSession(planId);

        expect(viewModel.chapterViewModel(64, 1), isNull);
        final chapter = viewModel.chapterViewModel(63, 1);
        expect(chapter, isNotNull);
        expect(identical(viewModel.chapterViewModel(63, 1), chapter), isTrue);
        expect(identical(viewModel.chapterViewModel(63, 2), chapter), isFalse);

        await viewModel.endSession();

        expect(viewModel.chapterViewModel(63, 1), isNull);
        expect(chapter!.states, isEmpty);
      },
    );

    test(
      'applies fresh states from setVerseRead to existing chapter',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Chapter External Update Test',
          goalType: GoalType.verses,
          goalValue: 10,
          bookIds: [63],
        );

        final viewModel = newViewModel();
        addTearDown(viewModel.dispose);
        await viewModel.startSession(planId);

        final chapter = viewModel.chapterViewModel(63, 1)!;
        await waitFor(() => chapter.states.isNotEmpty);
        await viewModel.setVerseRead(
          bookId: 63,
          chapter: 1,
          verse: 3,
          read: true,
        );

        expect(chapter.states[3]!.readCount, 1);
        expect(chapter.states[3]!.readThisSession, isTrue);
        expect(chapter.revision, greaterThan(0));
      },
    );
  });

  group('goal celebration', () {
    test(
      'celebrates the goal once per day and suppresses it on restart',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Goal Celebration Test',
          goalType: GoalType.verses,
          goalValue: 2,
          bookIds: [63],
        );

        final viewModel = newViewModel();
        await viewModel.startSession(planId);

        var goalReachedCount = 0;
        final subscription = viewModel.goalReached.listen(
          (_) => goalReachedCount++,
        );
        addTearDown(subscription.cancel);

        await viewModel.setVerseRead(
          bookId: 63,
          chapter: 1,
          verse: 1,
          read: true,
        );
        await Future<void>.delayed(Duration.zero);
        expect(goalReachedCount, 0);

        await viewModel.setVerseRead(
          bookId: 63,
          chapter: 1,
          verse: 2,
          read: true,
        );
        await Future<void>.delayed(Duration.zero);
        expect(goalReachedCount, 1);

        await viewModel.endSession();
        await Future<void>.delayed(Duration.zero);
        expect(goalReachedCount, 1);

        await viewModel.startSession(planId);
        expect(viewModel.sessionRuntime?.goalAlreadyReachedToday, isTrue);

        await viewModel.setVerseRead(
          bookId: 63,
          chapter: 1,
          verse: 3,
          read: true,
        );
        await Future<void>.delayed(Duration.zero);
        expect(goalReachedCount, 1);

        viewModel.dispose();
      },
    );

    test('celebrates a minutes goal after enough elapsed time', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Minutes Goal Test',
        goalType: GoalType.minutes,
        goalValue: 1,
        bookIds: [63],
      );
      await seedDayProgress(planId, verses: 0, seconds: 59);

      final viewModel = newViewModel();
      await viewModel.startSession(planId);

      var goalReachedCount = 0;
      final subscription = viewModel.goalReached.listen((_) {
        goalReachedCount++;
      });
      addTearDown(subscription.cancel);

      await Future<void>.delayed(const Duration(milliseconds: 2500));
      await viewModel.endSession();
      await Future<void>.delayed(Duration.zero);

      expect(goalReachedCount, 1);

      viewModel.dispose();
    });
  });

  group('book completion notifications', () {
    test(
      'completing chapter 1 of a multi-chapter book does not notify and advances the cursor to the next chapter',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Multi-Chapter Book Test',
          goalType: GoalType.verses,
          goalValue: 10,
          bookIds: [19, 20],
        );

        final viewModel = newViewModel();
        await viewModel.startSession(planId);

        int bookCompletedCount = 0;
        BookCompletedEvent? lastCompletion;
        final subscription = viewModel.bookCompleted.listen((event) {
          bookCompletedCount++;
          lastCompletion = event;
        });
        addTearDown(subscription.cancel);

        expect(getIt<BibleNavigation>().getVerseCount(19, 1), 6);
        for (int v = 1; v <= 6; v++) {
          await viewModel.setVerseRead(
            bookId: 19,
            chapter: 1,
            verse: v,
            read: true,
          );
        }

        expect(bookCompletedCount, 0);
        expect(lastCompletion, isNull);

        final stats = (await stack.queries.getPlanSummary(
          planId,
        ))!.bookProgress;
        expect(stats[19]!.versesRead, 6);
        final resume = (await stack.queries.getPlanSummary(
          planId,
        ))!.resumePosition;
        expect(resume, isNotNull);
        expect(resume!.bookId, 19);
        expect(resume.chapter, 2);
        expect(resume.verse, 1);

        viewModel.dispose();
      },
    );

    test(
      'checking the final verse of a book before earlier chapters does not notify',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Early Final Verse Test',
          goalType: GoalType.verses,
          goalValue: 10,
          bookIds: [19, 20],
        );

        final viewModel = newViewModel();
        await viewModel.startSession(planId);

        int bookCompletedCount = 0;
        final subscription = viewModel.bookCompleted.listen((_) {
          bookCompletedCount++;
        });
        addTearDown(subscription.cancel);

        await viewModel.setVerseRead(
          bookId: 19,
          chapter: 150,
          verse: 6,
          read: true,
        );

        expect(bookCompletedCount, 0);

        final stats = (await stack.queries.getPlanSummary(
          planId,
        ))!.bookProgress;
        expect(stats[19]!.versesRead, 1);

        viewModel.dispose();
      },
    );

    test(
      'completing all verses out of order notifies on the final unread verse',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Short Epistles',
          goalType: GoalType.verses,
          goalValue: 15,
          bookIds: [63, 64],
        );

        final viewModel = newViewModel();
        await viewModel.startSession(planId);

        BookCompletedEvent? completionReceived;
        final subscription = viewModel.bookCompleted.listen((event) {
          completionReceived = event;
        });
        addTearDown(subscription.cancel);

        for (int v = 2; v <= 13; v++) {
          await viewModel.setVerseRead(
            bookId: 63,
            chapter: 1,
            verse: v,
            read: true,
          );
        }
        expect(completionReceived, isNull);

        var stats = (await stack.queries.getPlanSummary(planId))!.bookProgress;
        expect(stats[63]!.versesRead, 12);

        await viewModel.setVerseRead(
          bookId: 63,
          chapter: 1,
          verse: 1,
          read: true,
        );
        await Future<void>.delayed(Duration.zero);

        expect(completionReceived?.completedBookId, 63);
        expect(completionReceived?.nextBookId, 64);
        expect(viewModel.nextResumePosition, isNotNull);
        expect(viewModel.nextResumePosition!.bookId, 64);
        expect(viewModel.nextResumePosition!.chapter, 1);
        expect(viewModel.nextResumePosition!.verse, 1);
        stats = (await stack.queries.getPlanSummary(planId))!.bookProgress;
        expect(stats[63]!.versesRead, 13);

        viewModel.dispose();
      },
    );

    test(
      'completing the final book has no next book or resume position',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Final Book Test',
          goalType: GoalType.verses,
          goalValue: 20,
          bookIds: [63],
        );

        final viewModel = newViewModel();
        await viewModel.startSession(planId);

        BookCompletedEvent? completionReceived;
        final subscription = viewModel.bookCompleted.listen((event) {
          completionReceived = event;
        });
        addTearDown(subscription.cancel);

        final verseCount = getIt<BibleNavigation>().getVerseCount(63, 1);
        for (var verse = 1; verse <= verseCount; verse++) {
          await viewModel.setVerseRead(
            bookId: 63,
            chapter: 1,
            verse: verse,
            read: true,
          );
        }
        await Future<void>.delayed(Duration.zero);

        expect(completionReceived?.completedBookId, 63);
        expect(completionReceived?.nextBookId, isNull);
        expect(completionReceived?.resumePosition, isNull);
        expect(viewModel.nextResumePosition, isNull);

        viewModel.dispose();
      },
    );
  });

  group('command serialization', () {
    test('concurrent verse marks both persist', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Concurrent Marks Test',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [63],
      );

      final viewModel = newViewModel();
      await viewModel.startSession(planId);

      final first = viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
      );
      final second = viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 2,
        read: true,
      );

      await first;
      await second;

      final session = await ReadingPlanUnitOfWork.run(
        database,
        (uow) => uow.session.getById(viewModel.sessionId!),
      );
      expect(session!.verses, 2);
      final stats = (await stack.queries.getPlanSummary(planId))!.bookProgress;
      expect(stats[63]!.versesRead, 2);

      viewModel.dispose();
    });

    test('ending a session waits for queued marks', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'End Waits Test',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [63],
      );

      final viewModel = newViewModel();
      await viewModel.startSession(planId);

      final mark = viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
      );
      final end = viewModel.endSession();

      await mark;
      await end;

      expect(viewModel.hasActiveSession, isFalse);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final sessions = (await stack.queries.getDayActivity(
        planId,
        today,
      )).sessions;
      expect(sessions, hasLength(1));
      expect(sessions.single.verses, 1);
      expect(sessions.single.endTime, isNotNull);

      viewModel.dispose();
    });

    test(
      'dispose finishes the current command and drops pending ones',
      () async {
        final planId = await planService.saveReadingPlan(
          planName: 'Dispose Drains Test',
          goalType: GoalType.verses,
          goalValue: 10,
          bookIds: [63],
        );

        final viewModel = newViewModel();
        await viewModel.startSession(planId);
        final sessionId = viewModel.sessionId!;

        final current = viewModel.setVerseRead(
          bookId: 63,
          chapter: 1,
          verse: 1,
          read: true,
        );
        final pending = viewModel.setVerseRead(
          bookId: 63,
          chapter: 1,
          verse: 2,
          read: true,
        );

        final pendingExpectation = expectLater(
          pending,
          throwsA(isA<SerialQueueClosed>()),
        );
        viewModel.dispose();

        await current;
        await pendingExpectation;

        final session = await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.session.getById(sessionId),
        );
        expect(session!.verses, 1);
      },
    );

    test('concurrent starts are serialized', () async {
      final planId = await planService.saveReadingPlan(
        planName: 'Concurrent Starts Test',
        goalType: GoalType.verses,
        goalValue: 10,
        bookIds: [63],
      );

      final viewModel = newViewModel();

      final first = viewModel.startSession(planId);
      final second = viewModel.startSession(planId);

      await first;
      await second;

      expect(viewModel.hasActiveSession, isTrue);
      expect(navigatedReferences, hasLength(2));

      final sessions = (await stack.queries.getDayActivity(
        planId,
        today(),
      )).sessions;
      expect(sessions, hasLength(2));
      expect(
        sessions.map((session) => session.sessionId),
        contains(viewModel.sessionId),
      );

      viewModel.dispose();
    });
  });

  group('disposal', () {
    test('closes event streams', () async {
      final viewModel = newViewModel();
      final goalDone = Completer<void>();
      final bookDone = Completer<void>();

      viewModel.goalReached.listen((_) {}, onDone: goalDone.complete);
      viewModel.bookCompleted.listen((_) {}, onDone: bookDone.complete);

      viewModel.dispose();

      await Future.wait([goalDone.future, bookDone.future]);
    });
  });
}
