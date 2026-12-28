import 'package:get_it/get_it.dart';
import 'package:gbt/app_state.dart';
import 'package:gbt/audio/audio_service.dart';
import 'package:gbt/changelog/changelog_service.dart';
import 'package:gbt/domains/original_text/bible_navigation.dart';
import 'package:gbt/data/bible_repository.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/services/app_guide/app_guide_manager.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reading_plan/reading_plan_backup_service.dart';
import 'package:gbt/reading_plan/reading_plan_service.dart';
import 'package:gbt/reading_plan/data_access/reading_plan_queries.dart';
import 'package:gbt/reading_plan/data_access/rs_database.dart';
import 'package:gbt/reading_plan/reading_session_service.dart';
import 'package:gbt/domains/resources/remote_asset_service.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/domains/resources/download_service.dart';
import 'package:gbt/domains/resources/file_service.dart';
import 'package:gbt/domains/original_text/original_text_repository.dart';
import 'package:gbt/word_study/data_access/lexicon_database.dart';
import 'package:gbt/services/logging/app_logger.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/features/downloads/resource_acquisition_ui.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:gbt/data/settings_repository.dart';

final getIt = GetIt.instance;

void setupServiceLocator() {
  getIt.registerSingleton<AppLogger>(AppLogger.createDefault());
  getIt.registerSingletonAsync<SettingsRepository>(() async {
    final settings = SettingsRepository();
    await settings.init();
    return settings;
  });
  // TODO: Maybe we should delay loading the lexicon until it is needed.
  getIt.registerSingletonAsync<LexiconsDatabase>(() async {
    final database = LexiconsDatabase();
    await database.init();
    return database;
  });
  getIt.registerLazySingleton<OriginalTextRepository>(
    () => OriginalTextRepository(),
  );
  getIt.registerSingletonAsync<BibleNavigation>(
    () async => BibleNavigation.create(getIt<OriginalTextRepository>()),
  );
  getIt.registerSingletonAsync<ReadingSessionDatabase>(() async {
    final settings = await getIt.getAsync<SettingsRepository>();
    await getIt.getAsync<BibleNavigation>();
    final database = ReadingSessionDatabase();
    await database.init();
    await settings.legacyDailyGoal.clear();
    return database;
  });
  getIt.registerLazySingleton<ReadingPlanQueries>(
    () => getIt<ReadingSessionDatabase>().queries,
  );
  getIt.registerLazySingleton<FileService>(() => FileService());
  getIt.registerLazySingleton<RemoteAssetService>(() => RemoteAssetService());
  getIt.registerLazySingleton<AppState>(() => AppState());
  getIt.registerLazySingleton<DownloadService>(() => DownloadService());
  getIt.registerLazySingleton<BibleRepository>(() => BibleRepository());
  getIt.registerLazySingleton<GlossRepository>(() => GlossRepository());
  getIt.registerLazySingleton<ResourceRepository>(() => ResourceRepository());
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
  getIt.registerLazySingleton<AppGuideManager>(() => AppGuideManager());
  getIt.registerLazySingleton<ChangelogService>(() => ChangelogService());
  getIt.registerLazySingleton<ReaderSettingsViewModel>(
    () => ReaderSettingsViewModel(),
  );
  getIt.registerLazySingleton<MessengerViewModel>(() => MessengerViewModel());
}
