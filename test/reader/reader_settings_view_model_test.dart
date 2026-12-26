import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingSettings extends SettingsRepository {
  _RecordingSettings({
    String glossLang = 'eng',
    String currentBible = SettingsRepository.defaultCurrentBible,
  }) : _glossLang = glossLang,
       _currentBible = currentBible {
    _glossLangListenable = ValueNotifier(_glossLang);
    _currentBibleListenable = ValueNotifier(_currentBible);
  }

  String _glossLang;
  late final ValueNotifier<String> _glossLangListenable;
  String _currentBible;
  late final ValueNotifier<String> _currentBibleListenable;

  final List<String> glossWrites = [];
  final List<String> bibleWrites = [];

  @override
  String get glossLang => _glossLang;

  @override
  ValueListenable<String> get glossLangListenable => _glossLangListenable;

  @override
  Future<void> setGlossLang(String code) async {
    glossWrites.add(code);
    _glossLang = code;
    _glossLangListenable.value = code;
  }

  @override
  String get currentBible => _currentBible;

  @override
  ValueListenable<String> get currentBibleListenable => _currentBibleListenable;

  @override
  Future<void> setCurrentBible(String bibleId) async {
    bibleWrites.add(bibleId);
    _currentBible = bibleId;
    _currentBibleListenable.value = bibleId;
  }
}

class _FakeResourceService implements ResourceService {
  _FakeResourceService({required this.resources, Set<String>? available})
    : available = available ?? {};

  final List<Resource> resources;
  Set<String> available;
  Object? acquireError;
  Completer<void>? acquireGate;
  final List<String> acquisitions = [];
  final List<bool> respectDeclineCacheCalls = [];

  @override
  Future<List<Resource>> getResourcesByType(
    ResourceType resourceType, {
    bool includeRemoved = true,
    String? langCode,
  }) async {
    return resources.where((r) => r.type == resourceType).toList();
  }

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

    expect(viewModel.hebrewFontScale, 1.5);
    expect(viewModel.greekFontScale, 1.5);
    expect(settings.hebrewFontScale, 1.5);
    expect(settings.greekFontScale, 1.5);
    expect(ReaderSettingsViewModel.isHebrew(39), isTrue);
    expect(ReaderSettingsViewModel.isHebrew(40), isFalse);
  });

  test('zoom and saves clamp and snap to the 0.1 grid', () async {
    viewModel.handleZoomForBook(1, 1.44);
    viewModel.handleZoomForBook(40, 0.2);
    await viewModel.saveFontScale(1.36);

    expect(viewModel.hebrewFontScale, 1.4);
    expect(viewModel.greekFontScale, 0.8);
    expect(viewModel.bibleFontScale, 1.4);
    expect(settings.hebrewFontScale, 1.4);
    expect(settings.greekFontScale, 0.8);
    expect(settings.bibleFontScale, 1.4);
  });

  test('saves and refreshes all persisted reader settings', () async {
    await viewModel.saveFontScale(1.3);
    expect(viewModel.bibleFontScale, 1.3);
    expect(settings.bibleFontScale, 1.3);

    await settings.setHebrewFontScale(1.75);
    await settings.setGreekFontScale(1.6);
    await settings.setBibleFontScale(1.4);
    await settings.setVerseLayout(VerseLayout.versePerLine);

    viewModel.refreshFromSettings();

    expect(viewModel.hebrewFontScale, 1.5);
    expect(viewModel.greekFontScale, 1.5);
    expect(viewModel.bibleFontScale, 1.4);
    expect(viewModel.verseLayout, VerseLayout.versePerLine);
    expect(viewModel.baseFontSize, SettingsRepository.baseFontSize);
  });

  test('subscribes to settings changes made outside the reader', () async {
    await settings.setHebrewFontScale(0.8);
    await settings.setGreekFontScale(1.1);
    await settings.setBibleFontScale(1.6);
    await settings.setVerseLayout(VerseLayout.versePerLine);
    await pumpEventQueue();

    expect(viewModel.hebrewFontScale, 0.8);
    expect(viewModel.greekFontScale, 1.1);
    expect(viewModel.bibleFontScale, 1.5);
    expect(viewModel.verseLayout, VerseLayout.versePerLine);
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
    final stale = ReaderSettingsViewModel();
    addTearDown(stale.dispose);

    expect(stale.hebrewFontScale, 1.1);
    expect(stale.greekFontScale, 0.8);
    expect(stale.bibleFontScale, 1.5);
    expect(stale.lexiconFontScale, 1.3);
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
    'keeps the parallel Bible panel state across settings refreshes',
    () async {
      viewModel.setParallelBibleEnabled(true);

      await viewModel.setHebrewFontScale(1.2);
      await settings.setGreekFontScale(1.3);
      await pumpEventQueue();

      expect(viewModel.parallelBibleEnabled, isTrue);
    },
  );

  test('notifies once per real settings change', () async {
    var notifications = 0;
    viewModel.addListener(() => notifications++);

    await viewModel.setHebrewFontScale(1.2);
    expect(notifications, 1);

    viewModel.refreshFromSettings();
    expect(notifications, 1);

    await settings.setCurrentReference(
      const Reference(bookId: 1, chapter: 2, verse: 3),
    );
    await pumpEventQueue();
    expect(notifications, 1);
  });

  test('updates every moved setting through the shared view model', () async {
    await viewModel.setHebrewFontScale(1.2);
    await viewModel.setGreekFontScale(1.3);
    await viewModel.setBibleFontScale(1.4);
    await viewModel.setLexiconFontScale(1.5);
    await viewModel.setVerseLayout(VerseLayout.versePerLine);

    expect(viewModel.hebrewFontScale, 1.2);
    expect(viewModel.greekFontScale, 1.3);
    expect(viewModel.bibleFontScale, 1.4);
    expect(viewModel.lexiconFontScale, 1.5);
    expect(viewModel.verseLayout, VerseLayout.versePerLine);
    expect(settings.hebrewFontScale, 1.2);
    expect(settings.greekFontScale, 1.3);
    expect(settings.bibleFontScale, 1.4);
    expect(settings.wordDetailsFontScale, 1.5);
    expect(settings.verseLayout, VerseLayout.versePerLine);
  });

  group('resources and selections', () {
    late _RecordingSettings recordingSettings;
    late _FakeResourceService resourceService;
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
      recordingSettings = _RecordingSettings(glossLang: 'eng');
      await recordingSettings.init();
      getIt.registerSingleton<SettingsRepository>(recordingSettings);
      resourceService = _FakeResourceService(resources: resources);
      getIt.registerSingleton<ResourceService>(resourceService);
      resourceViewModel = ReaderSettingsViewModel();
    });

    tearDown(() {
      resourceViewModel.dispose();
    });

    test('loads resources and resolves current names', () async {
      await resourceViewModel.refreshResources();

      expect(resourceViewModel.bibleResources, hasLength(2));
      expect(resourceViewModel.glossResources, hasLength(2));
      expect(resourceViewModel.currentBibleName, 'BSB');
      expect(resourceViewModel.currentGlossLanguageName, 'English');
    });

    test(
      'commits the selected bible after the resource is available',
      () async {
        resourceService.available = {'bible:spa_blm'};

        final selected = await resourceViewModel.selectBible('spa_blm');

        expect(selected, isTrue);
        expect(recordingSettings.bibleWrites, ['spa_blm']);
        expect(recordingSettings.currentBible, 'spa_blm');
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
        recordingSettings.currentBible,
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
      getIt.registerSingleton<SettingsRepository>(recordingSettings);
      resourceViewModel = ReaderSettingsViewModel();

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
        expect(recordingSettings.glossLang, 'spa');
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
      expect(recordingSettings.glossLang, 'eng');
    });

    test('gloss download failure leaves the previous language', () async {
      resourceService.acquireError = const ResourceAcquisitionFailedException(
        ResourceType.gloss,
        'spa',
      );

      final selected = await resourceViewModel.selectGlossLang('spa');

      expect(selected, isFalse);
      expect(recordingSettings.glossWrites, isEmpty);
      expect(recordingSettings.glossLang, 'eng');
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
      expect(recordingSettings.glossLang, 'spa');
    });

    test('reselecting the same gloss language does nothing', () async {
      final selected = await resourceViewModel.selectGlossLang('eng');

      expect(selected, isFalse);
      expect(resourceService.acquisitions, isEmpty);
      expect(recordingSettings.glossWrites, isEmpty);
      expect(recordingSettings.glossLang, 'eng');
    });
  });
}
