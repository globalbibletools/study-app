import 'package:get_it/get_it.dart';
import 'package:gbt/app_state.dart';
import 'package:gbt/domains/audio/audio_service.dart';
import 'package:gbt/domains/changelog/changelog_repository.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/domains/bible_core/bible_query_service.dart';
import 'package:gbt/domains/bible_core/gloss_query_service.dart';
import 'package:gbt/features/app_guides/app_guides_view_model.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/domains/reading_plans/reading_plan_backup_service.dart';
import 'package:gbt/domains/reading_plans/reading_plan_service.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';
import 'package:gbt/domains/reading_plans/reading_plan_query_service.dart';
import 'package:gbt/domains/reading_plans/verse_state_repository.dart';
import 'package:gbt/domains/reading_plans/reading_session_service.dart';
import 'package:gbt/domains/resources/remote_asset_service.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/domains/resources/download_service.dart';
import 'package:gbt/domains/resources/file_service.dart';
import 'package:gbt/domains/bible_core/original_text_query_service.dart';
import 'package:gbt/domains/bible_core/lexicon_query_service.dart';
import 'package:gbt/services/logging/app_logger.dart';
import 'package:gbt/domains/resources/resource_database.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/features/downloads/resource_acquisition_ui.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:gbt/domains/settings/settings_repository.dart';

final getIt = GetIt.instance;

void setupServiceLocator() {
  getIt.registerSingleton<AppLogger>(AppLogger.createDefault());
  getIt.registerSingletonAsync<SettingsRepository>(() async {
    final settings = SettingsRepository();
    await settings.init();
    return settings;
  });
  getIt.registerLazySingleton<OriginalTextQueryService>(
    () => OriginalTextQueryService(),
  );
  getIt.registerLazySingleton<LexiconQueryService>(() => LexiconQueryService());
  getIt.registerSingletonAsync<BibleNavigation>(
    () async => BibleNavigation.create(getIt<OriginalTextQueryService>()),
  );
  getIt.registerSingletonAsync<ReadingPlanDatabase>(() async {
    final settings = await getIt.getAsync<SettingsRepository>();
    final navigation = await getIt.getAsync<BibleNavigation>();
    final database = ReadingPlanDatabase(
      verseInventoryProvider: verseInventoryProviderFor(navigation),
      legacyDailyGoal: () => settings.legacyDailyGoal.value,
    );
    await database.init();
    await settings.legacyDailyGoal.clear();
    return database;
  });
  getIt.registerLazySingleton<ReadingPlanQueryService>(
    () => ReadingPlanQueryService(
      getIt<ReadingPlanDatabase>(),
      verseInventoryProvider: verseInventoryProviderFor(
        getIt<BibleNavigation>(),
      ),
    ),
  );
  getIt.registerLazySingleton<FileService>(() => FileService());
  getIt.registerLazySingleton<RemoteAssetService>(() => RemoteAssetService());
  getIt.registerLazySingleton<AppState>(() => AppState());
  getIt.registerLazySingleton<DownloadService>(() => DownloadService());
  getIt.registerLazySingleton<BibleQueryService>(() => BibleQueryService());
  getIt.registerLazySingleton<GlossQueryService>(() => GlossQueryService());
  getIt.registerLazySingleton<ResourceDatabase>(() => ResourceDatabase.open());
  getIt.registerLazySingleton<ResourceQueryService>(
    () => ResourceQueryService(getIt<ResourceDatabase>()),
  );
  getIt.registerLazySingleton<ResourceService>(
    () => ResourceService(acquisitionUi: showResourceAcquisitionUi),
  );
  getIt.registerLazySingleton<AudioService>(() => AudioService());
  getIt.registerLazySingleton<ReadingPlanBackupService>(
    () => ReadingPlanBackupService(),
  );
  getIt.registerLazySingleton<ReadingPlanService>(() => ReadingPlanService());
  getIt.registerLazySingleton<ReadingSessionService>(
    () => ReadingSessionService(),
  );
  getIt.registerLazySingleton<ReadingSessionViewModel>(
    () => ReadingSessionViewModel(),
  );
  getIt.registerLazySingleton<AppGuidesViewModel>(() => AppGuidesViewModel());
  getIt.registerLazySingleton<ChangelogRepository>(() => ChangelogRepository());
  getIt.registerLazySingleton<ReaderSettingsViewModel>(
    () => ReaderSettingsViewModel(),
  );
  getIt.registerLazySingleton<MessengerViewModel>(() => MessengerViewModel());
}
