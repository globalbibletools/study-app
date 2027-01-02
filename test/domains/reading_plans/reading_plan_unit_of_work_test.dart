import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';
import 'package:gbt/domains/reading_plans/reading_plan_repository.dart';
import 'package:gbt/domains/reading_plans/reading_plan_unit_of_work.dart';
import 'package:gbt/domains/reading_plans/verse_state_repository.dart';
import 'package:gbt/domains/reading_plans/model.dart';

import '../../fixtures/bible_navigation_fixture.dart';

Matcher _closedError() => isA<StateError>().having(
  (error) => error.message,
  'message',
  'Reading plan unit of work is closed',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReadingPlanDatabase database;

  setUp(() async {
    final navigation = createTestBibleNavigation();
    database = ReadingPlanDatabase.inMemory(
      verseInventoryProvider: verseInventoryProviderFor(navigation),
      legacyDailyGoal: () => null,
    );
    await database.init();
  });

  tearDown(() async {
    await database.close();
  });

  Future<int> createPlan(String name) {
    return ReadingPlanUnitOfWork.run(
      database,
      (uow) => uow.readingPlans.commit(
        ReadingPlan(
          id: 0,
          planName: name,
          createdAt: DateTime(2026, 1, 1),
          goalType: GoalType.verses,
          goalValue: 10,
          isBookmarked: false,
          bookIds: const [63],
        ),
      ),
    );
  }

  test('commits writes when the callback succeeds', () async {
    final planId = await createPlan('Committed');

    final plan = await ReadingPlanUnitOfWork.run(
      database,
      (uow) => uow.readingPlans.getById(planId),
    );
    expect(plan!.id, planId);
    expect(plan.planName, 'Committed');
  });

  test('rolls back writes when the callback throws', () async {
    await expectLater(
      ReadingPlanUnitOfWork.run(database, (uow) async {
        await uow.readingPlans.commit(
          ReadingPlan(
            id: 0,
            planName: 'Rolled Back',
            createdAt: DateTime(2026, 1, 1),
            goalType: GoalType.verses,
            goalValue: 10,
            isBookmarked: false,
            bookIds: const [63],
          ),
        );
        throw StateError('abort');
      }),
      throwsA(isA<StateError>()),
    );

    final plan = await ReadingPlanUnitOfWork.run(
      database,
      (uow) => uow.readingPlans.getById(1),
    );
    expect(plan!.planName, isNot('Rolled Back'));
  });

  test('rejects nested units of work', () async {
    await expectLater(
      ReadingPlanUnitOfWork.run(
        database,
        (uow) => ReadingPlanUnitOfWork.run(
          database,
          (inner) => inner.readingPlans.getById(1),
        ),
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'Reading plan units of work cannot be nested',
        ),
      ),
    );
  });

  test('closes repository access after the callback returns', () async {
    late ReadingPlanUnitOfWork captured;
    await ReadingPlanUnitOfWork.run(database, (uow) async {
      captured = uow;
    });

    expect(() => captured.readingPlans, throwsA(_closedError()));
    expect(() => captured.session, throwsA(_closedError()));
    expect(() => captured.sessionLog, throwsA(_closedError()));
    expect(() => captured.verseState, throwsA(_closedError()));
    expect(() => captured.daySummary, throwsA(_closedError()));
  });
}
