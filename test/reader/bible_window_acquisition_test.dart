import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/audio/audio_service.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/data/bible_repository.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_audio_service.dart';
import '../fixtures/fake_bible_repository.dart';
import '../fixtures/fake_messenger_view_model.dart';
import '../fixtures/fake_resource_repository.dart';
import '../fixtures/fake_resource_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBibleRepository repository;
  late FakeResourceService resourceService;
  late FakeMessengerViewModel messenger;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    getIt.registerLazySingleton<ReaderSettingsViewModel>(
      () => ReaderSettingsViewModel(),
    );

    final settings = SettingsRepository();
    await settings.init();
    repository = FakeBibleRepository();
    resourceService = FakeResourceService();
    messenger = FakeMessengerViewModel();

    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<ResourceRepository>(FakeResourceRepository());
    getIt.registerSingleton<BibleRepository>(repository);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<MessengerViewModel>(messenger);
    getIt.registerSingleton<BibleNavigation>(
      BibleNavigation.withCounts({(1, 1): 31}),
    );
    getIt.registerSingleton<AudioService>(FakeAudioService());
  });

  tearDown(() async {
    await getIt.reset();
  });

  test('a declined acquisition closes the parallel Bible panel', () async {
    repository.missing = true;
    resourceService.acquireGate = Completer<void>();
    resourceService.acquireError = const ResourceAcquisitionDeclinedException(
      ResourceType.bible,
      'eng_bsb',
    );

    final reader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
    );
    addTearDown(reader.dispose);
    final settings = getIt<ReaderSettingsViewModel>();
    settings.setParallelBibleEnabled(true);

    final window = reader.bibleWindow;
    for (var i = 0; i < 100 && resourceService.acquireCalls == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }

    expect(resourceService.acquireCalls, 1);
    expect(resourceService.lastRespectDeclineCache, isFalse);
    expect(reader.isSinglePanel, isFalse);

    resourceService.acquireGate!.complete();
    await window.idle;

    expect(reader.isSinglePanel, isTrue);
    expect(messenger.messages, isEmpty);
  });
}
