import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';
import 'package:gbt/domains/reading_plans/reading_plan_query_service.dart';
import 'package:gbt/domains/reading_plans/reading_plan_service.dart';
import 'package:gbt/domains/reading_plans/reading_session_service.dart';
import 'package:gbt/domains/reading_plans/verse_state_repository.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';

import 'bible_navigation_fixture.dart';
import 'fake_messenger_view_model.dart';
import 'settings_repository_fixture.dart';

class ReadingPlanTestStack {
  ReadingPlanTestStack._({
    required this.database,
    required this.queries,
    required this.planService,
    required this.sessionService,
    required this.sessionViewModel,
    required this.messenger,
    required this.bibleNavigation,
  });

  static Future<ReadingPlanTestStack> create() async {
    await getIt.reset();

    final bibleNavigation = createTestBibleNavigation();
    getIt.registerSingleton<BibleNavigation>(bibleNavigation);
    final settings = await createTestSettingsRepository();
    getIt.registerSingleton(settings);
    final verseInventoryProvider = verseInventoryProviderFor(bibleNavigation);

    final database = ReadingPlanDatabase.inMemory(
      verseInventoryProvider: verseInventoryProvider,
      legacyDailyGoal: () => settings.legacyDailyGoal.value,
    );
    await database.init();
    getIt.registerSingleton<ReadingPlanDatabase>(database);

    final planService = ReadingPlanService();
    final sessionService = ReadingSessionService();
    final messenger = FakeMessengerViewModel();

    final queries = ReadingPlanQueryService(
      database,
      verseInventoryProvider: verseInventoryProvider,
    );
    getIt.registerSingleton<ReadingPlanQueryService>(queries);
    getIt.registerSingleton<ReadingPlanService>(planService);
    getIt.registerSingleton<ReadingSessionService>(sessionService);
    getIt.registerSingleton<MessengerViewModel>(messenger);

    final sessionViewModel = ReadingSessionViewModel();
    getIt.registerSingleton<ReadingSessionViewModel>(sessionViewModel);

    return ReadingPlanTestStack._(
      database: database,
      queries: queries,
      planService: planService,
      sessionService: sessionService,
      sessionViewModel: sessionViewModel,
      messenger: messenger,
      bibleNavigation: bibleNavigation,
    );
  }

  final ReadingPlanDatabase database;
  final ReadingPlanQueryService queries;
  final ReadingPlanService planService;
  final ReadingSessionService sessionService;
  final ReadingSessionViewModel sessionViewModel;
  final FakeMessengerViewModel messenger;
  final BibleNavigation bibleNavigation;

  bool _databaseDisposed = false;
  bool _sessionViewModelDisposed = false;

  Future<void> disposeDatabase() async {
    if (_databaseDisposed) return;
    await database.close();
    _databaseDisposed = true;
  }

  void disposeSessionViewModel() {
    if (_sessionViewModelDisposed) return;
    sessionViewModel.dispose();
    _sessionViewModelDisposed = true;
  }

  Future<void> dispose() async {
    disposeSessionViewModel();
    messenger.dispose();
    await disposeDatabase();
    await getIt.reset();
  }
}
