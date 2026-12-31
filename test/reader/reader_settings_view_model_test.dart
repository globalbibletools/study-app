import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/settings/setting.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/logging/app_logger.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_resource_query_service.dart';
import '../fixtures/recording_log_writer.dart';

class _RecordingSettings extends SettingsRepository {
  _RecordingSettings({
    String glossLang = 'eng',
    String currentBible = SettingsRepository.defaultCurrentBible,
  }) {
    _glossLang = Setting(
      glossLang,
      defaultValue: 'eng',
      persist: (code) async {
        if (code != null) glossWrites.add(code);
      },
    );
    _currentBible = Setting(
      currentBible,
      defaultValue: SettingsRepository.defaultCurrentBible,
      persist: (bibleId) async {
        if (bibleId != null) bibleWrites.add(bibleId);
      },
    );
  }

  late final Setting<String> _glossLang;

  @override
  Setting<String> get glossLang => _glossLang;

  late final Setting<String> _currentBible;

  @override
  Setting<String> get currentBible => _currentBible;

  final List<String> glossWrites = [];
  final List<String> bibleWrites = [];
}

class _FakeResourceService implements ResourceService {
  _FakeResourceService({Set<String>? available}) : available = available ?? {};

  Set<String> available;
  Object? acquireError;
  Completer<void>? acquireGate;
  final List<String> acquisitions = [];
  final List<bool> respectDeclineCacheCalls = [];

  @override
  Future<bool> resourceExists(ResourceType resourceType, String id) async {
    return available.contains('${resourceType.name}:$id');
  }

  @override
  Future<void> acquireResource(
    ResourceType type,
    String id, {
    bool respectDeclineCache = true,
  }) async {
    final key = '${type.name}:$id';
    acquisitions.add(key);
    respectDeclineCacheCalls.add(respectDeclineCache);
    if (available.contains(key)) return;
    if (acquireGate != null) await acquireGate!.future;
    if (acquireError != null) throw acquireError!;
    available.add(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsRepository settings;
  late ReaderSettingsViewModel viewModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    settings = SettingsRepository();
    await settings.init();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<ResourceQueryService>(FakeResourceQueryService());
    viewModel = ReaderSettingsViewModel();
  });

  tearDown(() async {
    viewModel.dispose();
    await getIt.reset();
  });

  test('routes zoom to Hebrew and Greek scales by book id', () async {
    viewModel.handleZoomForBook(1, 1.5);
    viewModel.handleZoomForBook(40, 2.0);
    await pumpEventQueue();

    expect(settings.hebrewFontScale.value, 1.5);
    expect(settings.greekFontScale.value, 1.5);
    expect(viewModel.hebrewFontScale.value, 1.5);
    expect(viewModel.greekFontScale.value, 1.5);
    expect(ReaderSettingsViewModel.isHebrew(39), isTrue);
    expect(ReaderSettingsViewModel.isHebrew(40), isFalse);
  });

  test('zoom clamps and snaps to the 0.1 grid', () async {
    viewModel.handleZoomForBook(1, 1.44);
    viewModel.handleZoomForBook(40, 0.2);
    await pumpEventQueue();

    expect(settings.hebrewFontScale.value, 1.4);
    expect(settings.greekFontScale.value, 0.8);
  });

  test('forwards the repository listenables without snapshotting', () async {
    expect(viewModel.hebrewFontScale, same(settings.hebrewFontScale));
    expect(viewModel.greekFontScale, same(settings.greekFontScale));
    expect(viewModel.bibleFontScale, same(settings.bibleFontScale));
    expect(viewModel.wordDetailsFontScale, same(settings.wordDetailsFontScale));
    expect(viewModel.verseLayout, same(settings.verseLayout));
    expect(viewModel.currentBible, same(settings.currentBible));
    expect(viewModel.glossLang, same(settings.glossLang));

    await settings.hebrewFontScale.set(1.3);
    expect(viewModel.hebrewFontScale.value, 1.3);
  });

  test('does not notify listeners for settings changes', () async {
    var notifications = 0;
    viewModel.addListener(() => notifications++);

    await settings.hebrewFontScale.set(1.2);
    await settings.greekFontScale.set(1.3);
    await settings.bibleFontScale.set(1.4);
    await settings.wordDetailsFontScale.set(1.5);
    await settings.verseLayout.set(VerseLayout.versePerLine);
    await settings.currentReference.set(
      const Reference(bookId: 1, chapter: 2, verse: 3),
    );
    await pumpEventQueue();

    expect(notifications, 0);
  });

  test('loads stale settings clamped and snapped', () async {
    SharedPreferences.setMockInitialValues({
      'hebrewFontScale': 1.08,
      'greekFontScale': 0.2,
      'bibleFontScale': 3.0,
      'wordDetailsFontScale': 1.34,
    });
    final staleSettings = SettingsRepository();
    await staleSettings.init();
    await getIt.reset();
    getIt.registerSingleton<SettingsRepository>(staleSettings);
    getIt.registerSingleton<ResourceQueryService>(FakeResourceQueryService());
    final stale = ReaderSettingsViewModel();
    addTearDown(stale.dispose);

    expect(stale.hebrewFontScale.value, 1.1);
    expect(stale.greekFontScale.value, 0.8);
    expect(stale.bibleFontScale.value, 1.5);
    expect(stale.wordDetailsFontScale.value, 1.3);
  });

  test('toggles the parallel Bible panel state', () {
    var notifications = 0;
    viewModel.addListener(() => notifications++);

    expect(viewModel.parallelBibleEnabled, isFalse);

    viewModel.setParallelBibleEnabled(true);
    expect(viewModel.parallelBibleEnabled, isTrue);
    expect(notifications, 1);

    viewModel.setParallelBibleEnabled(true);
    expect(notifications, 1);

    viewModel.toggleParallelBible();
    expect(viewModel.parallelBibleEnabled, isFalse);
    expect(notifications, 2);
  });

  test(
    'keeps the parallel Bible panel state across settings changes',
    () async {
      viewModel.setParallelBibleEnabled(true);

      await settings.hebrewFontScale.set(1.2);
      await settings.greekFontScale.set(1.3);
      await pumpEventQueue();

      expect(viewModel.parallelBibleEnabled, isTrue);
    },
  );

  group('resources and selections', () {
    late _RecordingSettings recordingSettings;
    late _FakeResourceService resourceService;
    late FakeResourceQueryService resourceQueryService;
    late RecordingLogWriter logWriter;
    late ReaderSettingsViewModel resourceViewModel;

    final resources = [
      Resource(id: 'eng_bsb', type: ResourceType.bible, resourceName: 'BSB'),
      Resource(
        id: 'spa_blm',
        type: ResourceType.bible,
        resourceName: 'Spanish',
      ),
      Resource(id: 'eng', type: ResourceType.gloss, resourceName: 'English'),
      Resource(id: 'spa', type: ResourceType.gloss, resourceName: 'Spanish'),
    ];

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await getIt.reset();
      logWriter = RecordingLogWriter();
      getIt.registerSingleton<AppLogger>(
        AppLogger(clock: () => DateTime.utc(2026, 1, 1), writers: [logWriter]),
      );
      recordingSettings = _RecordingSettings(glossLang: 'eng');
      await recordingSettings.init();
      getIt.registerSingleton<SettingsRepository>(recordingSettings);
      resourceService = _FakeResourceService();
      getIt.registerSingleton<ResourceService>(resourceService);
      resourceQueryService = FakeResourceQueryService(resources: resources);
      getIt.registerSingleton<ResourceQueryService>(resourceQueryService);
      resourceViewModel = ReaderSettingsViewModel();
      await pumpEventQueue();
    });

    tearDown(() {
      resourceViewModel.dispose();
    });

    test('loads resources and resolves current names', () async {
      expect(resourceViewModel.bibleResources, hasLength(2));
      expect(resourceViewModel.glossResources, hasLength(2));
      expect(resourceViewModel.currentBibleName, 'BSB');
      expect(resourceViewModel.currentGlossLanguageName, 'English');
    });

    test('display names follow the current settings', () async {
      await recordingSettings.currentBible.set('spa_blm');
      await recordingSettings.glossLang.set('spa');

      expect(resourceViewModel.currentBibleName, 'Spanish');
      expect(resourceViewModel.currentGlossLanguageName, 'Spanish');
    });

    test('watches resources including removed entries', () {
      expect(
        resourceQueryService.resourceWatchRequests,
        containsAll([
          (type: ResourceType.bible, includeRemoved: true, langCode: null),
          (type: ResourceType.gloss, includeRemoved: true, langCode: null),
        ]),
      );
    });

    test('updates resource lists on repository emissions', () async {
      resourceQueryService.setResources(ResourceType.bible, [
        Resource(id: 'deu', type: ResourceType.bible, resourceName: 'German'),
      ]);
      await pumpEventQueue();

      expect(resourceViewModel.bibleResources, hasLength(1));
      expect(resourceViewModel.bibleResources.single.resourceName, 'German');
      expect(resourceViewModel.glossResources, hasLength(2));
    });

    test('logs and ignores resource stream errors', () async {
      resourceQueryService.emitResourceError(
        ResourceType.bible,
        StateError('bible failed'),
      );
      resourceQueryService.emitResourceError(
        ResourceType.gloss,
        StateError('gloss failed'),
      );
      await pumpEventQueue();

      expect(resourceViewModel.bibleResources, hasLength(2));
      expect(resourceViewModel.glossResources, hasLength(2));
      expect(
        logWriter.statements.map((statement) => statement.message),
        containsAll([
          'Failed to load bible resources',
          'Failed to load gloss resources',
        ]),
      );
    });

    test('cancels resource subscriptions on dispose', () async {
      expect(resourceQueryService.resourceWatcherCount(ResourceType.bible), 1);
      expect(resourceQueryService.resourceWatcherCount(ResourceType.gloss), 1);

      resourceViewModel.dispose();
      await pumpEventQueue();

      expect(resourceQueryService.resourceWatcherCount(ResourceType.bible), 0);
      expect(resourceQueryService.resourceWatcherCount(ResourceType.gloss), 0);
      resourceViewModel = ReaderSettingsViewModel();
      await pumpEventQueue();
    });

    test(
      'commits the selected bible after the resource is available',
      () async {
        resourceService.available = {'bible:spa_blm'};

        final selected = await resourceViewModel.selectBible('spa_blm');

        expect(selected, isTrue);
        expect(recordingSettings.bibleWrites, ['spa_blm']);
        expect(recordingSettings.currentBible.value, 'spa_blm');
        expect(resourceService.respectDeclineCacheCalls, [false]);
      },
    );

    test('declining the bible download leaves the previous bible', () async {
      resourceService.acquireError = const ResourceAcquisitionDeclinedException(
        ResourceType.bible,
        'spa_blm',
      );

      final selected = await resourceViewModel.selectBible('spa_blm');

      expect(selected, isFalse);
      expect(recordingSettings.bibleWrites, isEmpty);
      expect(
        recordingSettings.currentBible.value,
        SettingsRepository.defaultCurrentBible,
      );
    });

    test('bible download failure leaves the previous bible', () async {
      resourceService.acquireError = const ResourceAcquisitionFailedException(
        ResourceType.bible,
        'spa_blm',
      );

      final selected = await resourceViewModel.selectBible('spa_blm');

      expect(selected, isFalse);
      expect(recordingSettings.bibleWrites, isEmpty);
    });

    test('does not write bible while its download is in progress', () async {
      resourceService.acquireGate = Completer<void>();

      final pending = resourceViewModel.selectBible('spa_blm');
      await pumpEventQueue();

      expect(resourceService.acquisitions, ['bible:spa_blm']);
      expect(recordingSettings.bibleWrites, isEmpty);

      resourceService.acquireGate!.complete();
      expect(await pending, isTrue);

      expect(recordingSettings.bibleWrites, ['spa_blm']);
    });

    test('reselecting the same bible produces no settings change', () async {
      resourceService.acquireError = const ResourceAcquisitionDeclinedException(
        ResourceType.bible,
        'eng_bsb',
      );
      recordingSettings = _RecordingSettings(
        glossLang: 'eng',
        currentBible: 'eng_bsb',
      );
      await recordingSettings.init();
      resourceViewModel.dispose();
      await getIt.reset();
      getIt.registerSingleton<ResourceService>(resourceService);
      getIt.registerSingleton<ResourceQueryService>(resourceQueryService);
      getIt.registerSingleton<SettingsRepository>(recordingSettings);
      resourceViewModel = ReaderSettingsViewModel();
      await pumpEventQueue();

      final selected = await resourceViewModel.selectBible('eng_bsb');

      expect(selected, isFalse);
      expect(recordingSettings.bibleWrites, isEmpty);
      expect(resourceService.acquisitions, ['bible:eng_bsb']);
    });

    test(
      'commits the gloss language after the resource is available',
      () async {
        resourceService.available = {'gloss:spa'};

        final selected = await resourceViewModel.selectGlossLang('spa');

        expect(selected, isTrue);
        expect(recordingSettings.glossWrites, ['spa']);
        expect(recordingSettings.glossLang.value, 'spa');
        expect(resourceService.respectDeclineCacheCalls, [true]);
      },
    );

    test('declining the gloss download leaves the previous language', () async {
      resourceService.acquireError = const ResourceAcquisitionDeclinedException(
        ResourceType.gloss,
        'spa',
      );

      final selected = await resourceViewModel.selectGlossLang('spa');

      expect(selected, isFalse);
      expect(recordingSettings.glossWrites, isEmpty);
      expect(recordingSettings.glossLang.value, 'eng');
    });

    test('gloss download failure leaves the previous language', () async {
      resourceService.acquireError = const ResourceAcquisitionFailedException(
        ResourceType.gloss,
        'spa',
      );

      final selected = await resourceViewModel.selectGlossLang('spa');

      expect(selected, isFalse);
      expect(recordingSettings.glossWrites, isEmpty);
      expect(recordingSettings.glossLang.value, 'eng');
    });

    test('does not write gloss while its download is in progress', () async {
      resourceService.acquireGate = Completer<void>();

      final pending = resourceViewModel.selectGlossLang('spa');
      await pumpEventQueue();

      expect(resourceService.acquisitions, ['gloss:spa']);
      expect(recordingSettings.glossWrites, isEmpty);

      resourceService.acquireGate!.complete();
      expect(await pending, isTrue);

      expect(recordingSettings.glossWrites, ['spa']);
      expect(recordingSettings.glossLang.value, 'spa');
    });

    test('reselecting the same gloss language does nothing', () async {
      final selected = await resourceViewModel.selectGlossLang('eng');

      expect(selected, isFalse);
      expect(resourceService.acquisitions, isEmpty);
      expect(recordingSettings.glossWrites, isEmpty);
      expect(recordingSettings.glossLang.value, 'eng');
    });
  });
}
