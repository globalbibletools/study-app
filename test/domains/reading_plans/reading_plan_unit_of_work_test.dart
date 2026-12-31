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
    return database.unitOfWork(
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

    final plans = await database.unitOfWork((uow) => uow.readingPlans.list());
    expect(plans.map((plan) => plan.id), contains(planId));
    expect(plans.map((plan) => plan.planName), contains('Committed'));
  });

  test('rolls back writes when the callback throws', () async {
    await expectLater(
      database.unitOfWork((uow) async {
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

    final plans = await database.unitOfWork((uow) => uow.readingPlans.list());
    expect(plans.map((plan) => plan.planName), isNot(contains('Rolled Back')));
  });

  test('rejects nested units of work', () async {
    await expectLater(
      database.unitOfWork(
        (uow) => database.unitOfWork((inner) => inner.readingPlans.list()),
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
    await database.unitOfWork((uow) async {
      captured = uow;
    });

    await expectLater(captured.readingPlans.list(), throwsA(_closedError()));
    await expectLater(captured.session.exportAll(), throwsA(_closedError()));
    await expectLater(captured.sessionLog.exportAll(), throwsA(_closedError()));
    await expectLater(captured.verseState.deleteAll(), throwsA(_closedError()));
    await expectLater(captured.daySummary.exportAll(), throwsA(_closedError()));
  });
}
