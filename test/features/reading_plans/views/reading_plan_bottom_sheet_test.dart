import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/components/bottom_sheet_header.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/domains/reading_plans/reading_plan_read_models.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';
import 'package:gbt/domains/reading_plans/session_repository.dart';
import 'package:gbt/domains/reading_plans/model.dart';
import 'package:gbt/domains/reading_plans/reading_plan_backup_service.dart';
import 'package:gbt/domains/reading_plans/reading_plan_service.dart';
import 'package:gbt/features/reading_plans/views/edit_reading_plan_view.dart';
import 'package:gbt/features/reading_plans/components/progress_circle.dart';
import 'package:gbt/features/reading_plans/components/reading_plan_card.dart';
import 'package:gbt/features/reading_plans/views/reading_plan_detail_view.dart';
import 'package:gbt/features/reading_plans/views/backup_restore_view.dart';
import 'package:gbt/features/reading_plans/views/reading_plan_bottom_sheet.dart';
import 'package:gbt/features/reading_plans/reading_plan_sheet_view_model.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/messaging/messenger_host.dart';
import 'package:gbt/domains/reading_plans/reading_plan_unit_of_work.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../fixtures/bible_navigation_fixture.dart';
import '../../../fixtures/fake_messenger_view_model.dart';
import '../../../fixtures/reading_plan_test_stack.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReadingPlanTestStack stack;
  late ReadingPlanDatabase database;
  late ReadingPlanService planService;
  late ReadingSessionViewModel sessionViewModel;
  late FakeMessengerViewModel messenger;
  late DateTime today;
  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    today = DateTime.now();
    stack = await ReadingPlanTestStack.create();
    database = stack.database;
    planService = stack.planService;
    sessionViewModel = stack.sessionViewModel;
    messenger = stack.messenger;
    tempDir = await Directory.systemTemp.createTemp(
      'reading_plan_bottom_sheet_',
    );
    final backupService = ReadingPlanBackupService(
      backupDirectory: Directory(p.join(tempDir.path, 'backups')),
    );
    getIt.registerSingleton<ReadingPlanBackupService>(backupService);

    for (final summary in await stack.queries.getPlanSummaries()) {
      await planService.deleteReadingPlan(summary.planId);
    }
  });

  tearDown(() async {
    await stack.dispose();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<int> createPlan({
    String name = 'Ruth',
    GoalType goalType = GoalType.verses,
    int goalValue = 10,
    List<int> bookIds = const [8],
  }) {
    return planService.saveReadingPlan(
      planName: name,
      goalType: goalType,
      goalValue: goalValue,
      bookIds: bookIds,
    );
  }

  Future<void> seedDayProgress(
    int planId, {
    int verses = 0,
    num minutes = 0,
    DateTime? date,
  }) async {
    final day = dateOnly(date ?? today);
    final seconds = (minutes * 60).round();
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

  Future<void> seedVerseReads(
    int planId,
    int bookId, {
    required int count,
  }) async {
    final inventory = createTestVerseInventory(bookIds: {bookId});
    var remaining = count;
    for (final entry in inventory.entries) {
      for (final verse in entry.value) {
        if (remaining == 0) return;
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.verseState.markRead(planId, bookId, entry.key.$2, verse),
        );
        remaining--;
      }
    }
  }

  Future<ReadingPlanSheetViewModel> newViewModel() {
    return ReadingPlanSheetViewModel.create();
  }

  Future<ReadingPlanSheetViewModel> newDirectViewModel() async {
    final viewModel = await newViewModel();
    addTearDown(viewModel.dispose);
    return viewModel;
  }

  Widget buildApp(Widget home) {
    return MaterialApp(
      locale: const Locale('en'),
      theme: lightTheme,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => Material(
        color: Theme.of(context).colorScheme.surface,
        child: MessengerHost(
          messenger: messenger,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      home: home,
    );
  }

  Future<void> waitFor(WidgetTester tester, bool Function() condition) async {
    for (var attempt = 0; attempt < 300; attempt++) {
      if (condition()) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    fail('Timed out waiting for the widget to update.');
  }

  Future<void> pumpSheet(WidgetTester tester) async {
    await tester.pumpWidget(buildApp(const _SheetLauncher()));
    await tester.tap(find.text('Open plans'));
    await waitFor(
      tester,
      () => find.byType(ReadingPlanBottomSheet).evaluate().isNotEmpty,
    );
    await tester.pumpAndSettle();
  }

  Future<List<String>> planNames() async {
    return [
      for (final summary in await stack.queries.getPlanSummaries())
        summary.planName,
    ];
  }

  group('rendering', () {
    testWidgets('shows the empty state and create button without plans', (
      tester,
    ) async {
      await pumpSheet(tester);

      expect(find.text('No reading plans.'), findsOneWidget);
      expect(find.text('Create your first plan below.'), findsOneWidget);
      expect(find.text('Create New Plan'), findsOneWidget);
      expect(find.byType(ReadingPlanCard), findsNothing);
    });

    testWidgets('shows the backup/restore action', (tester) async {
      await pumpSheet(tester);

      expect(find.byType(BottomSheetHeader), findsOneWidget);
      expect(find.byIcon(Icons.save_alt), findsOneWidget);
      expect(find.byTooltip('Backup/restore'), findsOneWidget);
    });

    testWidgets('is a simple sheet without scaffold, app bar, or back', (
      tester,
    ) async {
      await pumpSheet(tester);

      expect(find.byType(ModalBottomSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ReadingPlanBottomSheet),
          matching: find.byType(Scaffold),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(ReadingPlanBottomSheet),
          matching: find.byType(AppBar),
        ),
        findsNothing,
      );
      expect(find.byType(BackButton), findsNothing);
      expect(find.byType(CloseButton), findsNothing);
    });

    testWidgets('back at the sheet root closes the sheet', (tester) async {
      await pumpSheet(tester);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(ReadingPlanBottomSheet), findsNothing);
      expect(find.byType(ModalBottomSheet), findsNothing);
      expect(find.text('Open plans'), findsOneWidget);
    });

    testWidgets('shows one card per plan', (tester) async {
      await tester.runAsync(() async {
        await createPlan(name: 'Ruth');
        await createPlan(name: 'Psalms', bookIds: const [19]);
      });

      await pumpSheet(tester);

      expect(find.byType(ReadingPlanCard), findsNWidgets(2));
      expect(find.text('Ruth'), findsOneWidget);
      expect(find.text('Psalms'), findsOneWidget);
    });

    testWidgets('shows the bookmark ribbon only for bookmarked plans', (
      tester,
    ) async {
      final bookmarkedId = (await tester.runAsync(
        () => createPlan(name: 'Bookmarked'),
      ))!;
      final plainId = (await tester.runAsync(
        () => createPlan(name: 'Plain', bookIds: const [19]),
      ))!;
      await tester.runAsync(
        () => planService.setReadingPlanBookmark(bookmarkedId, true),
      );

      await pumpSheet(tester);

      expect(
        find.byKey(ValueKey('plan-bookmark-ribbon-$bookmarkedId')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('plan-bookmark-ribbon-$plainId')),
        findsNothing,
      );
    });

    testWidgets('shows the remaining verses for today', (tester) async {
      final planId = (await tester.runAsync(() => createPlan()))!;
      await tester.runAsync(() => seedDayProgress(planId, verses: 3));

      await pumpSheet(tester);

      expect(find.text('7 verses left today'), findsOneWidget);
    });

    testWidgets('shows the remaining minutes for today', (tester) async {
      final planId = (await tester.runAsync(
        () => createPlan(goalType: GoalType.minutes, goalValue: 30),
      ))!;
      await tester.runAsync(() => seedDayProgress(planId, minutes: 18));

      await pumpSheet(tester);

      expect(find.text('12 minutes left today'), findsOneWidget);
    });

    testWidgets('shows a check and completion label when the goal is reached', (
      tester,
    ) async {
      final planId = (await tester.runAsync(() => createPlan()))!;
      await tester.runAsync(() => seedDayProgress(planId, verses: 12));

      await pumpSheet(tester);

      final label = find.byKey(ValueKey('plan-daily-goal-$planId'));
      expect(label, findsOneWidget);
      expect(find.text('Daily Goal Reached'), findsOneWidget);
      expect(
        find.descendant(of: label, matching: find.byIcon(Icons.check)),
        findsOneWidget,
      );
    });

    testWidgets('shows overall progress and read over total verses', (
      tester,
    ) async {
      final planId = (await tester.runAsync(() => createPlan()))!;
      await tester.runAsync(() => seedVerseReads(planId, 8, count: 66));

      await pumpSheet(tester);

      final card = find.byType(ReadingPlanCard);
      final circle = tester.widget<ProgressCircle>(
        find.descendant(of: card, matching: find.byType(ProgressCircle)),
      );
      expect(circle.percent, closeTo(66 / 85, 1e-9));
      expect(circle.size, 32);
      expect(find.text('66/85 verses'), findsOneWidget);
    });

    testWidgets('shows edit but no delete action', (tester) async {
      await tester.runAsync(() => createPlan());

      await pumpSheet(tester);

      final card = find.byType(ReadingPlanCard);
      expect(
        find.descendant(of: card, matching: find.byIcon(Icons.edit_outlined)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: card,
          matching: find.byIcon(Icons.delete_outline_rounded),
        ),
        findsNothing,
      );
    });
  });

  group('refresh', () {
    test('create propagates a load error from a closed database', () async {
      stack.disposeDatabase();
      await Future<void>.delayed(const Duration(milliseconds: 100));

      await expectLater(newViewModel(), throwsA(isA<Object>()));
    });

    testWidgets('show reports load errors without opening the sheet', (
      tester,
    ) async {
      await tester.runAsync(() async {
        stack.disposeDatabase();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });

      await tester.pumpWidget(buildApp(const _SheetLauncher()));
      await tester.tap(find.text('Open plans'));
      await waitFor(tester, () => messenger.messages.isNotEmpty);
      await tester.pumpAndSettle();

      expect(find.byType(ReadingPlanBottomSheet), findsNothing);
      final l10n = AppLocalizations.of(
        tester.element(find.text('Open plans')),
      )!;
      expect(messenger.messages.single.text, l10n.errorLoadingContent);

      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
    });

    test('replaces the plan list with the latest database state', () async {
      await createPlan(name: 'First');
      final viewModel = await newDirectViewModel();
      expect(viewModel.plans.map((plan) => plan.planName), ['First']);

      await createPlan(name: 'Second', bookIds: const [19]);
      await viewModel.refresh();

      expect(
        viewModel.plans.map((plan) => plan.planName),
        containsAll(['First', 'Second']),
      );
    });

    test('rapid refreshes share one execution', () async {
      await createPlan(name: 'Concurrent');
      final viewModel = await newDirectViewModel();

      final first = viewModel.refresh();
      final second = viewModel.refresh();

      expect(identical(first, second), isTrue);
      await Future.wait([first, second]);

      expect(viewModel.plans.single.planName, 'Concurrent');
    });

    test(
      'does not notify when disposed while a refresh is in flight',
      () async {
        await createPlan(name: 'Dispose');
        final viewModel = await ReadingPlanSheetViewModel.create();
        var notifications = 0;
        viewModel.addListener(() => notifications++);

        final future = viewModel.refresh();
        viewModel.dispose();

        await future;
        expect(notifications, 0);
      },
    );
  });

  group('edit', () {
    testWidgets('creates a real plan and refreshes the list', (tester) async {
      await pumpSheet(tester);

      await tester.tap(find.text('Create New Plan'));
      await waitFor(
        tester,
        () => find.byType(EditReadingPlanView).evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();
      final route =
          ModalRoute.of(tester.element(find.byType(EditReadingPlanView)))!
              as PageRoute<dynamic>;
      expect(route.fullscreenDialog, isTrue);
      expect(
        find.descendant(
          of: find.byType(EditReadingPlanView),
          matching: find.byType(CloseButton),
        ),
        findsOneWidget,
      );
      expect(
        find.byType(ReadingPlanBottomSheet, skipOffstage: false),
        findsOneWidget,
      );

      final editor = tester.widget<EditReadingPlanView>(
        find.byType(EditReadingPlanView),
      );
      editor.viewModel.setBooks([8]);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'New Plan');
      await tester.tap(find.text('Save Reading Plan'));
      await waitFor(
        tester,
        () =>
            find.byType(EditReadingPlanView).evaluate().isEmpty &&
            find.text('New Plan').evaluate().isNotEmpty,
      );

      expect(find.text('New Plan'), findsOneWidget);
      expect(await tester.runAsync(planNames), contains('New Plan'));
    });

    testWidgets('edits a real plan and refreshes the list', (tester) async {
      await tester.runAsync(() => createPlan(name: 'Ruth'));
      await pumpSheet(tester);

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await waitFor(
        tester,
        () => find.byType(EditReadingPlanView).evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();

      final route =
          ModalRoute.of(tester.element(find.byType(EditReadingPlanView)))!
              as PageRoute<dynamic>;
      expect(route.fullscreenDialog, isTrue);
      expect(
        find.descendant(
          of: find.byType(EditReadingPlanView),
          matching: find.byType(CloseButton),
        ),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextFormField), 'Edited Ruth');
      await tester.tap(find.text('Update Reading Plan'));
      await waitFor(
        tester,
        () =>
            find.byType(EditReadingPlanView).evaluate().isEmpty &&
            find.text('Edited Ruth').evaluate().isNotEmpty,
      );

      expect(find.text('Edited Ruth'), findsOneWidget);
      expect(await tester.runAsync(planNames), contains('Edited Ruth'));
    });
  });

  group('view plan', () {
    testWidgets('opens the real detail panel and refreshes on return', (
      tester,
    ) async {
      final planId = (await tester.runAsync(() => createPlan(name: 'Ruth')))!;
      await pumpSheet(tester);

      await tester.tap(find.text('Ruth'));
      await waitFor(
        tester,
        () => find.byType(ReadingPlanDetailView).evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReadingPlanDetailView), findsOneWidget);
      final route =
          ModalRoute.of(tester.element(find.byType(ReadingPlanDetailView)))!
              as PageRoute<dynamic>;
      expect(route.fullscreenDialog, isTrue);
      expect(
        find.descendant(
          of: find.byType(ReadingPlanDetailView),
          matching: find.byType(CloseButton),
        ),
        findsOneWidget,
      );
      expect(
        find.byType(ReadingPlanBottomSheet, skipOffstage: false),
        findsOneWidget,
      );

      await tester.runAsync(() async {
        final plan = await ReadingPlanUnitOfWork.run(
          database,
          (uow) => uow.readingPlans.getById(planId),
        );
        await ReadingPlanUnitOfWork.run(
          database,
          (uow) =>
              uow.readingPlans.commit(plan!.copyWith(planName: 'Renamed Ruth')),
        );
      });
      await tester.tap(
        find.descendant(
          of: find.byType(ReadingPlanDetailView),
          matching: find.byType(CloseButton),
        ),
      );
      await waitFor(
        tester,
        () => find.text('Renamed Ruth').evaluate().isNotEmpty,
      );

      expect(find.text('Renamed Ruth'), findsOneWidget);
    });
  });

  group('dialog navigation', () {
    testWidgets(
      'backup/restore opens above the sheet and refreshes on return',
      (tester) async {
        await pumpSheet(tester);

        await tester.tap(find.byIcon(Icons.save_alt));
        await waitFor(
          tester,
          () => find.byType(BackupRestoreView).evaluate().isNotEmpty,
        );
        await tester.pumpAndSettle();

        final route =
            ModalRoute.of(tester.element(find.byType(BackupRestoreView)))!
                as PageRoute<dynamic>;
        expect(route.fullscreenDialog, isTrue);
        expect(
          find.descendant(
            of: find.byType(BackupRestoreView),
            matching: find.byType(CloseButton),
          ),
          findsOneWidget,
        );
        expect(
          find.byType(ReadingPlanBottomSheet, skipOffstage: false),
          findsOneWidget,
        );

        await tester.runAsync(() => createPlan(name: 'Restored Plan'));
        await tester.tap(
          find.descendant(
            of: find.byType(BackupRestoreView),
            matching: find.byType(CloseButton),
          ),
        );
        await waitFor(
          tester,
          () => find.text('Restored Plan').evaluate().isNotEmpty,
        );
        await tester.pumpAndSettle();

        expect(find.byType(BackupRestoreView), findsNothing);
        expect(find.byType(ReadingPlanBottomSheet), findsOneWidget);
        expect(find.text('Restored Plan'), findsOneWidget);
      },
    );

    testWidgets('edit from detail stays on the root stack above the sheet', (
      tester,
    ) async {
      await tester.runAsync(() => createPlan(name: 'Ruth'));
      await pumpSheet(tester);

      await tester.tap(find.text('Ruth'));
      await waitFor(
        tester,
        () => find.byType(ReadingPlanDetailView).evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await waitFor(
        tester,
        () => find.byType(EditReadingPlanView).evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();

      expect(
        find.byType(ReadingPlanDetailView, skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.byType(ReadingPlanBottomSheet, skipOffstage: false),
        findsOneWidget,
      );
      final route =
          ModalRoute.of(tester.element(find.byType(EditReadingPlanView)))!
              as PageRoute<dynamic>;
      expect(route.fullscreenDialog, isFalse);
      expect(
        find.descendant(
          of: find.byType(EditReadingPlanView),
          matching: find.byType(BackButton),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: find.byType(EditReadingPlanView),
          matching: find.byType(BackButton),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(EditReadingPlanView), findsNothing);
      expect(find.byType(ReadingPlanDetailView), findsOneWidget);

      await tester.runAsync(() async {
        final config = (await stack.queries.getPlanSummaries()).single.config;
        await planService.saveReadingPlan(
          planId: config.planId,
          planName: 'Renamed Ruth',
          goalType: config.dailyGoal.type,
          goalValue: config.dailyGoal.value,
          bookIds: config.bookIds,
        );
      });
      await tester.tap(
        find.descendant(
          of: find.byType(ReadingPlanDetailView),
          matching: find.byType(CloseButton),
        ),
      );
      await waitFor(
        tester,
        () => find.text('Renamed Ruth').evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();

      expect(find.byType(ReadingPlanDetailView), findsNothing);
      expect(find.byType(ReadingPlanBottomSheet), findsOneWidget);
      expect(find.text('Renamed Ruth'), findsOneWidget);
    });
  });

  group('resume', () {
    testWidgets('starts a real session and closes the sheet', (tester) async {
      final planId = (await tester.runAsync(() => createPlan()))!;

      await pumpSheet(tester);

      final resumeButton = find.byKey(ValueKey('plan-resume-$planId'));
      expect(resumeButton, findsOneWidget);
      expect(
        find.descendant(of: resumeButton, matching: find.text('Ruth 1:1')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: resumeButton,
          matching: find.byIcon(Icons.chevron_right),
        ),
        findsOneWidget,
      );

      final buttonRect = tester.getRect(resumeButton);
      await tester.tapAt(Offset(buttonRect.center.dx, buttonRect.bottom - 2));
      await waitFor(
        tester,
        () => find.byType(ReadingPlanBottomSheet).evaluate().isEmpty,
      );

      expect(find.text('Open plans'), findsOneWidget);
      expect(sessionViewModel.hasActiveSession, isTrue);

      final sessions = await tester.runAsync(
        () async => (await stack.queries.getDayActivity(
          planId,
          dateOnly(today),
        )).sessions,
      );
      expect(sessions, hasLength(1));

      stack.disposeSessionViewModel();
    });

    testWidgets('starting from detail unwinds detail and the sheet', (
      tester,
    ) async {
      final planId = (await tester.runAsync(() => createPlan()))!;
      await pumpSheet(tester);

      await tester.tap(find.text('Ruth'));
      await waitFor(
        tester,
        () => find.byType(ReadingPlanDetailView).evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start at Ruth 1:1'));
      await waitFor(
        tester,
        () =>
            find.byType(ReadingPlanDetailView).evaluate().isEmpty &&
            find.byType(ReadingPlanBottomSheet).evaluate().isEmpty,
      );

      expect(find.byType(ModalBottomSheet), findsNothing);
      expect(find.text('Open plans'), findsOneWidget);
      expect(sessionViewModel.hasActiveSession, isTrue);
      final sessions = await tester.runAsync(
        () async => (await stack.queries.getDayActivity(
          planId,
          dateOnly(today),
        )).sessions,
      );
      expect(sessions, hasLength(1));

      stack.disposeSessionViewModel();
    });

    test('startReadingSession throws when the plan is gone', () async {
      final planId = await createPlan();
      final viewModel = await newDirectViewModel();
      final plan = viewModel.plans.single;
      await planService.deleteReadingPlan(planId);

      await expectLater(
        viewModel.startReadingSession(plan),
        throwsA(isA<StateError>()),
      );
    });
  });
}

class _SheetLauncher extends StatelessWidget {
  const _SheetLauncher();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () => ReadingPlanBottomSheet.show(context),
          child: const Text('Open plans'),
        ),
      ),
    );
  }
}

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);
