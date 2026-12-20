import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/reading_plan/data_access/reading_plan_queries.dart';
import 'package:gbt/reading_plan/data_access/reading_plan_read_models.dart';
import 'package:gbt/reading_plan/data_access/rs_database.dart';
import 'package:gbt/reading_plan/reading_plan_service.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fixtures/reading_plan_test_stack.dart';

class _DelayedVerseStatesQueries extends ReadingPlanQueries {
  _DelayedVerseStatesQueries(this._delegate, Database database)
    : super(database, verseInventoryProvider: (_) async => const {});

  final ReadingPlanQueries _delegate;
  final firstFillGate = Completer<void>();
  final staleSnapshotCaptured = Completer<void>();
  int _chapterStatesCalls = 0;

  @override
  Future<ReadingPlanSummary?> getPlanSummary(int planId, {DateTime? today}) {
    return _delegate.getPlanSummary(planId, today: today);
  }

  @override
  Future<SessionRuntime?> getSessionRuntime(int sessionId) {
    return _delegate.getSessionRuntime(sessionId);
  }

  @override
  Future<Map<int, VerseReadState>> getVerseReadStates(
    int sessionId,
    int bookId,
    int chapter,
  ) async {
    _chapterStatesCalls++;
    if (_chapterStatesCalls == 1) {
      final stale = await _delegate.getVerseReadStates(
        sessionId,
        bookId,
        chapter,
      );
      if (!staleSnapshotCaptured.isCompleted) {
        staleSnapshotCaptured.complete();
      }
      await firstFillGate.future;
      return stale;
    }
    return _delegate.getVerseReadStates(sessionId, bookId, chapter);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReadingPlanTestStack stack;
  late ReadingSessionDatabase database;
  late ReadingPlanService planService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    stack = await ReadingPlanTestStack.create();
    database = stack.database;
    planService = stack.planService;
  });

  tearDown(() => stack.dispose());

  ReadingSessionViewModel newViewModel() {
    return ReadingSessionViewModel();
  }

  Future<int> createPlan() {
    return planService.saveReadingPlan(
      planName: 'Chapter View Model Test',
      goalType: GoalType.verses,
      goalValue: 10,
      bookIds: [63],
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

  test('toggle routes through session without optimistic update', () async {
    final planId = await createPlan();
    final viewModel = newViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.startSession(planId);

    final chapter = viewModel.chapterViewModel(63, 1)!;
    await waitFor(() => chapter.states.isNotEmpty);
    final initialRevision = chapter.revision;

    chapter.toggleVerseRead(2);

    expect(chapter.states[2]?.readThisSession ?? false, isFalse);
    expect(chapter.revision, initialRevision);

    await waitFor(() => chapter.states[2]?.readThisSession == true);
    expect(viewModel.sessionRuntime?.versesToday, 1);
    expect(chapter.revision, greaterThan(initialRevision));

    chapter.toggleVerseRead(2);

    await waitFor(() => chapter.states[2]?.readThisSession == false);
    expect(viewModel.sessionRuntime?.versesToday, 0);
  });

  test('drops a stale first fill after a newer state update', () async {
    final planId = await createPlan();
    final dummyDatabase = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
    );
    addTearDown(dummyDatabase.close);
    final delayed = _DelayedVerseStatesQueries(
      stack.database.queries,
      dummyDatabase,
    );
    await getIt.unregister<ReadingPlanQueries>();
    getIt.registerSingleton<ReadingPlanQueries>(delayed);

    final viewModel = newViewModel();
    addTearDown(viewModel.dispose);
    await viewModel.startSession(planId);

    final chapter = viewModel.chapterViewModel(63, 1)!;
    await delayed.staleSnapshotCaptured.future;

    await viewModel.setVerseRead(bookId: 63, chapter: 1, verse: 1, read: true);
    expect(chapter.states[1]!.readThisSession, isTrue);
    final revisionAfterFresh = chapter.revision;

    delayed.firstFillGate.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(chapter.states[1]!.readThisSession, isTrue);
    expect(chapter.revision, revisionAfterFresh);
  });

  test(
    'ending a session clears chapter view models and a new session refills',
    () async {
      final planId = await createPlan();
      final viewModel = newViewModel();
      addTearDown(viewModel.dispose);
      await viewModel.startSession(planId);

      final firstChapter = viewModel.chapterViewModel(63, 1)!;
      await waitFor(() => firstChapter.states.isNotEmpty);
      await viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
      );
      expect(firstChapter.states[1]!.readThisSession, isTrue);

      await viewModel.endSession();

      expect(viewModel.chapterViewModel(63, 1), isNull);
      expect(firstChapter.states, isEmpty);

      await viewModel.startSession(planId);

      final secondChapter = viewModel.chapterViewModel(63, 1)!;
      expect(identical(secondChapter, firstChapter), isFalse);
      await waitFor(() => secondChapter.states.isNotEmpty);
      expect(secondChapter.states[1]!.readCount, 1);
      expect(secondChapter.states[1]!.readThisSession, isFalse);
    },
  );

  test(
    'starting a new session clears and refills existing chapter view model',
    () async {
      final planId = await createPlan();
      final viewModel = newViewModel();
      addTearDown(viewModel.dispose);
      await viewModel.startSession(planId);

      final chapter = viewModel.chapterViewModel(63, 1)!;
      await waitFor(() => chapter.states.isNotEmpty);
      await viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
      );
      final previousSessionId = viewModel.sessionId!;

      await viewModel.startSession(planId);

      expect(viewModel.sessionId, isNot(previousSessionId));
      expect(identical(viewModel.chapterViewModel(63, 1), chapter), isTrue);
      await waitFor(
        () => chapter.states.isNotEmpty && chapter.states[1]?.readCount == 1,
      );
      expect(chapter.states[1]!.readThisSession, isFalse);
    },
  );

  test(
    'day rollover keeps chapter view models and cumulative read state',
    () async {
      final planId = await createPlan();
      final viewModel = newViewModel();
      addTearDown(viewModel.dispose);
      await viewModel.startSession(planId);

      final chapter = viewModel.chapterViewModel(63, 1)!;
      await waitFor(() => chapter.states.isNotEmpty);
      await viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 1,
        read: true,
      );

      final previousSessionId = viewModel.sessionId!;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final session = (await database.session.getById(previousSessionId))!;
      await database.session.commit(
        session.copyWith(
          rsDate: yesterday,
          startTime: yesterday.add(const Duration(hours: 9)),
        ),
      );
      viewModel.debugSetSessionDay(yesterday);

      await viewModel.setVerseRead(
        bookId: 63,
        chapter: 1,
        verse: 2,
        read: true,
      );

      expect(viewModel.sessionId, isNot(previousSessionId));
      expect(identical(viewModel.chapterViewModel(63, 1), chapter), isTrue);
      expect(chapter.states[1]!.readCount, 1);
      expect(chapter.states[1]!.readThisSession, isFalse);
      expect(chapter.states[2]!.readCount, 1);
      expect(chapter.states[2]!.readThisSession, isTrue);
    },
  );
}
