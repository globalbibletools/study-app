import 'dart:async';
import 'dart:io';
import 'dart:ui' show TextDirection;

import 'package:database_builder/database_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/data/bible_repository.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/logging/app_logger.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/word_study/similar_verses_view_model.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/word_study/ui/verse_results_list.dart';
import 'package:gbt/design/components/windowed_list.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fixtures/fake_gloss_repository.dart';
import '../fixtures/fake_resource_repository.dart';
import '../fixtures/fake_resource_service.dart';
import '../fixtures/recording_log_writer.dart';
import 'fakes.dart';

Future<WindowedListPage<VerseResult>> _firstPage(
  SimilarVersesViewModel viewModel,
) {
  return viewModel.loader(
    cursor: null,
    limit: defaultWindowedListPageSize,
    direction: WindowedListDirection.forward,
  );
}

Resource _bible({
  required String id,
  String name = 'Translation',
  InstallState installState = InstallState.installed,
}) {
  return Resource(
    id: id,
    type: ResourceType.bible,
    resourceName: name,
    creatorName: 'Creator',
    installableDetails: InstallableDetails(
      serverState: ServerState.available,
      serverUpdatedAt: '2023-01-01',
      sha256: 'abc',
      size: 1000,
      url: 'http://example.com',
      installState: installState,
    ),
  );
}

Future<String> _createBibleDatabase(Directory dir, String id) async {
  final path = p.join(dir.path, '$id.db');
  final db = await openDatabase(
    path,
    version: 1,
    onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE ${BibleSchema.bibleTextTable} (
          ${BibleSchema.colId} INTEGER PRIMARY KEY AUTOINCREMENT,
          ${BibleSchema.colReference} INTEGER NOT NULL,
          ${BibleSchema.colText} TEXT NOT NULL,
          ${BibleSchema.colFormat} TEXT NOT NULL
        );
      ''');
      await db.insert(BibleSchema.bibleTextTable, {
        BibleSchema.colReference: const Reference(
          bookId: 8,
          chapter: 4,
          verse: 17,
        ).toPackedInt,
        BibleSchema.colText: 'Parallel verse text',
        BibleSchema.colFormat: 'p',
      });
    },
  );
  await db.close();
  return path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testWord = 'דָּוִד';
  const testStrongsCode = 'H1732';
  const ruth417 = Reference(bookId: 8, chapter: 4, verse: 17);

  late SettingsRepository settings;
  late FakeWordStudyHebrewGreekDatabase hebrewGreekDatabase;
  late FakeResourceService resourceService;
  late FakeResourceRepository resourceRepository;
  late FakeGlossRepository glossRepository;

  void useResourceService(FakeResourceService service) {
    resourceService = service;
    getIt.unregister<ResourceService>();
    getIt.registerSingleton<ResourceService>(service);
  }

  void useResourceRepository(FakeResourceRepository repository) {
    resourceRepository = repository;
    getIt.unregister<ResourceRepository>();
    getIt.registerSingleton<ResourceRepository>(repository);
  }

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();

    settings = SettingsRepository();
    await settings.init();
    hebrewGreekDatabase = FakeWordStudyHebrewGreekDatabase();
    resourceService = FakeResourceService();
    resourceRepository = FakeResourceRepository();
    glossRepository = FakeGlossRepository();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<HebrewGreekDatabase>(hebrewGreekDatabase);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<ResourceRepository>(resourceRepository);
    getIt.registerSingleton<GlossRepository>(glossRepository);
    getIt.registerSingleton<BibleRepository>(BibleRepository());
  });

  tearDown(() async {
    await getIt.reset();
  });

  test('create loads root and initial root results', () async {
    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    addTearDown(viewModel.dispose);

    expect(viewModel.root, 'דּוֹד');
    final page = await _firstPage(viewModel);
    expect(page.items.map((result) => result.reference), [ruth417]);
    final result = page.items.single;
    expect(result.words.single.id, 'w1');
    expect(result.highlightedWordIds, {'w1'});
    expect(result.parallelVerses, isEmpty);
    expect(page.previousCursor, isNull);
    expect(page.nextCursor, isNull);
    expect(page.totalCount, 1);
    expect(viewModel.searchType, SearchType.root);
    expect(viewModel.isRtl, isTrue);
  });

  test('create rethrows core root and result failures', () async {
    hebrewGreekDatabase.throwOnRoot = true;
    await expectLater(
      SimilarVersesViewModel.create(testWord, testStrongsCode),
      throwsA(isA<StateError>()),
    );

    hebrewGreekDatabase
      ..throwOnRoot = false
      ..throwOnReferences = true;
    await expectLater(
      SimilarVersesViewModel.create(testWord, testStrongsCode),
      throwsA(isA<StateError>()),
    );
  });

  test('create keeps resource stream failures non-fatal', () async {
    final logWriter = RecordingLogWriter();
    getIt.registerSingleton<AppLogger>(
      AppLogger(clock: () => DateTime.utc(2026, 1, 1), writers: [logWriter]),
    );
    useResourceRepository(
      FakeResourceRepository(
        watchErrors: {ResourceType.bible: StateError('resource failure')},
      ),
    );

    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    addTearDown(viewModel.dispose);

    expect(viewModel.root, 'דּוֹד');
    final page = await _firstPage(viewModel);
    expect(page.items.map((result) => result.reference), [ruth417]);
    expect(viewModel.availableBibles, isEmpty);
    expect(
      logWriter.statements.map((statement) => statement.message),
      contains('Error loading available bible translations'),
    );

    final bible = _bible(id: 'eng_ult');
    resourceRepository.setResources(ResourceType.bible, [bible]);
    await pumpEventQueue();

    expect(viewModel.availableBibles, [bible]);
  });

  test('create waits for the initial available bibles emission', () async {
    final bible = _bible(id: 'eng_ult');
    final gate = Completer<void>();
    useResourceRepository(
      FakeResourceRepository(resources: [bible])..watchGate = gate,
    );

    var completed = false;
    final pending = SimilarVersesViewModel.create(testWord, testStrongsCode)
        .then((viewModel) {
          completed = true;
          return viewModel;
        });
    await pumpEventQueue();
    expect(completed, isFalse);

    gate.complete();
    final viewModel = await pending;
    addTearDown(viewModel.dispose);

    expect(viewModel.availableBibles, [bible]);
  });

  test('available bibles follow repository emissions', () async {
    final first = _bible(id: 'eng_ult');
    final second = _bible(id: 'eng_bsb');
    useResourceRepository(FakeResourceRepository(resources: [first]));

    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    addTearDown(viewModel.dispose);
    expect(viewModel.availableBibles, [first]);

    var notifications = 0;
    viewModel.addListener(() => notifications++);

    resourceRepository.setResources(ResourceType.bible, [second]);
    await pumpEventQueue();

    expect(viewModel.availableBibles, [second]);
    expect(notifications, 1);
  });

  test('logs and clears available bibles on later stream errors', () async {
    final bible = _bible(id: 'eng_ult');
    final logWriter = RecordingLogWriter();
    getIt.registerSingleton<AppLogger>(
      AppLogger(clock: () => DateTime.utc(2026, 1, 1), writers: [logWriter]),
    );
    useResourceRepository(FakeResourceRepository(resources: [bible]));

    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    addTearDown(viewModel.dispose);
    expect(viewModel.availableBibles, [bible]);

    resourceRepository.emitResourceError(
      ResourceType.bible,
      StateError('stream failure'),
    );
    await pumpEventQueue();

    expect(viewModel.availableBibles, isEmpty);
    expect(
      logWriter.statements.map((statement) => statement.message),
      contains('Error loading available bible translations'),
    );
  });

  test('watches bible resources and cancels on dispose', () async {
    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );

    expect(
      resourceRepository.resourceWatchRequests,
      contains((
        type: ResourceType.bible,
        includeRemoved: true,
        langCode: null,
      )),
    );
    expect(resourceRepository.resourceWatcherCount(ResourceType.bible), 1);

    viewModel.dispose();
    await pumpEventQueue();

    expect(resourceRepository.resourceWatcherCount(ResourceType.bible), 0);
  });

  test('gloss text direction follows the gloss language setting', () async {
    glossRepository.directions.addAll({
      'eng': ResourceLanguageTextDirection.ltr,
      'spa': ResourceLanguageTextDirection.rtl,
    });

    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    addTearDown(viewModel.dispose);
    expect(viewModel.glossTextDirection, TextDirection.ltr);
    expect(viewModel.glossLangCode, 'eng');

    await settings.glossLang.set('spa');
    await pumpEventQueue();

    expect(viewModel.glossTextDirection, TextDirection.rtl);
    expect(viewModel.glossLangCode, 'spa');
    expect(glossRepository.directionLangCodes, ['eng', 'spa']);
  });

  test('search switches between root and exact results', () async {
    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    addTearDown(viewModel.dispose);

    await viewModel.search(SearchType.exact);
    expect(viewModel.searchType, SearchType.exact);
    var page = await _firstPage(viewModel);
    expect(
      page.items.map((result) => result.reference),
      hebrewGreekDatabase.exactReferences,
    );

    await viewModel.search(SearchType.root);
    expect(viewModel.searchType, SearchType.root);
    page = await _firstPage(viewModel);
    expect(
      page.items.map((result) => result.reference),
      hebrewGreekDatabase.references,
    );
  });

  test('loader pages forward and backward with cursors', () async {
    hebrewGreekDatabase.references = [
      for (var verse = 1; verse <= 7; verse++)
        Reference(bookId: 8, chapter: 4, verse: verse),
    ];
    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    addTearDown(viewModel.dispose);

    final first = await viewModel.loader(
      cursor: null,
      limit: 3,
      direction: WindowedListDirection.forward,
    );
    expect(first.items.map((result) => result.reference.verse), [1, 2, 3]);
    expect(first.previousCursor, isNull);
    expect(first.nextCursor, 3);
    expect(first.totalCount, 7);

    final second = await viewModel.loader(
      cursor: first.nextCursor,
      limit: 3,
      direction: WindowedListDirection.forward,
    );
    expect(second.items.map((result) => result.reference.verse), [4, 5, 6]);
    expect(second.previousCursor, 3);
    expect(second.nextCursor, 6);

    final last = await viewModel.loader(
      cursor: second.nextCursor,
      limit: 3,
      direction: WindowedListDirection.forward,
    );
    expect(last.items.map((result) => result.reference.verse), [7]);
    expect(last.previousCursor, 6);
    expect(last.nextCursor, isNull);

    final backward = await viewModel.loader(
      cursor: 4,
      limit: 3,
      direction: WindowedListDirection.backward,
    );
    expect(backward.items.map((result) => result.reference.verse), [2, 3, 4]);
    expect(backward.previousCursor, 1);
    expect(backward.nextCursor, 4);
  });

  test('isWordHighlighted checks root or exact properly', () async {
    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    addTearDown(viewModel.dispose);

    final word = HebrewGreekWord(
      id: 'w1',
      reference: ruth417,
      text: 'דָּוִד',
      strongsCode: 'H1732',
    );
    expect(viewModel.isWordHighlighted(word, SearchType.root), isTrue);
    expect(viewModel.isWordHighlighted(word, SearchType.exact), isTrue);

    final otherWord = HebrewGreekWord(
      id: 'w2',
      reference: ruth417,
      text: 'שְׁלֹמֹה',
      strongsCode: 'H8010',
    );
    expect(viewModel.isWordHighlighted(otherWord, SearchType.root), isFalse);
    expect(viewModel.isWordHighlighted(otherWord, SearchType.exact), isFalse);
  });

  test('create loads selected bibles and parallel verses', () async {
    final tempDir = await Directory.systemTemp.createTemp('similar_verses_vm_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });
    final dbPath = await _createBibleDatabase(tempDir, 'eng_ult');

    SharedPreferences.setMockInitialValues({
      'occurrenceParallelBibles': ['eng_ult'],
    });
    settings = SettingsRepository();
    await settings.init();
    getIt.unregister<SettingsRepository>();
    getIt.registerSingleton<SettingsRepository>(settings);

    final bible = _bible(id: 'eng_ult', name: 'Unlocked Literal Translation');
    resourceService = FakeResourceService(existingIds: {'eng_ult'});
    useResourceService(resourceService);
    useResourceRepository(
      FakeResourceRepository(
        resources: [bible],
        language: ResourceLanguage(
          code: 'eng',
          name: 'English',
          textDirection: ResourceLanguageTextDirection.rtl,
        ),
      ),
    );
    getIt.unregister<BibleRepository>();
    getIt.registerSingleton<BibleRepository>(BibleRepository());
    resourceService.localPaths['eng_ult'] = dbPath;

    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    addTearDown(() async {
      viewModel.dispose();
      await Future<void>.delayed(Duration.zero);
    });

    expect(viewModel.availableBibles, [bible]);
    expect(viewModel.isBibleSelected('eng_ult'), isTrue);

    final result = (await _firstPage(viewModel)).items.single;
    final parallel = result.parallelVerses;
    expect(parallel, hasLength(1));
    expect(parallel.single.bibleId, 'eng_ult');
    expect(parallel.single.badge, 'ULT');
    expect(parallel.single.text, 'Parallel verse text');
    expect(parallel.single.textDirection, TextDirection.rtl);
  });

  test(
    'silently removes persisted unavailable bibles without acquiring',
    () async {
      SharedPreferences.setMockInitialValues({
        'occurrenceParallelBibles': ['missing_bible', 'eng_ult'],
      });
      settings = SettingsRepository();
      await settings.init();
      getIt.unregister<SettingsRepository>();
      getIt.registerSingleton<SettingsRepository>(settings);

      final tempDir = await Directory.systemTemp.createTemp(
        'similar_verses_vm_',
      );
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      final dbPath = await _createBibleDatabase(tempDir, 'eng_ult');
      final bible = _bible(id: 'eng_ult');
      resourceService = FakeResourceService(existingIds: {'eng_ult'});
      resourceService.localPaths['eng_ult'] = dbPath;
      useResourceService(resourceService);
      useResourceRepository(
        FakeResourceRepository(
          resources: [bible],
          language: ResourceLanguage(
            code: 'eng',
            name: 'English',
            textDirection: ResourceLanguageTextDirection.ltr,
          ),
        ),
      );
      getIt.unregister<BibleRepository>();
      getIt.registerSingleton<BibleRepository>(BibleRepository());

      final viewModel = await SimilarVersesViewModel.create(
        testWord,
        testStrongsCode,
      );
      addTearDown(viewModel.dispose);

      final result = (await _firstPage(viewModel)).items.single;
      expect(result.parallelVerses, hasLength(1));
      expect(result.parallelVerses.single.bibleId, 'eng_ult');
      expect(settings.occurrenceParallelBibles.value, ['eng_ult']);
      expect(resourceService.acquiredIds, isEmpty);
      expect(viewModel.isBibleSelected('eng_ult'), isTrue);
      expect(viewModel.isBibleSelected('missing_bible'), isFalse);
    },
  );

  test(
    'silently removes a selected bible that vanishes before first query',
    () async {
      SharedPreferences.setMockInitialValues({
        'occurrenceParallelBibles': ['eng_ult'],
      });
      settings = SettingsRepository();
      await settings.init();
      getIt.unregister<SettingsRepository>();
      getIt.registerSingleton<SettingsRepository>(settings);

      final bible = _bible(id: 'eng_ult');
      resourceService = FakeResourceService(existingIds: {'eng_ult'});
      useResourceService(resourceService);
      useResourceRepository(FakeResourceRepository(resources: [bible]));
      getIt.unregister<BibleRepository>();
      getIt.registerSingleton<BibleRepository>(BibleRepository());

      final viewModel = await SimilarVersesViewModel.create(
        testWord,
        testStrongsCode,
      );
      addTearDown(viewModel.dispose);

      final result = (await _firstPage(viewModel)).items.single;

      expect(result.parallelVerses, isEmpty);
      expect(settings.occurrenceParallelBibles.value, isEmpty);
      expect(resourceService.acquiredIds, isEmpty);
      expect(viewModel.isBibleSelected('eng_ult'), isFalse);
    },
  );

  test('toggleBible persists selection and acquires resources', () async {
    final bible = _bible(
      id: 'eng_ult',
      name: 'Unlocked Literal Translation',
      installState: InstallState.notInstalled,
    );
    final installed = _bible(
      id: 'eng_ult',
      name: 'Unlocked Literal Translation',
    );
    resourceService = FakeResourceService();
    resourceService.onAcquired = (type, id) {
      if (type == ResourceType.bible && id == 'eng_ult') {
        resourceRepository.setResources(ResourceType.bible, [installed]);
      }
    };
    useResourceService(resourceService);
    useResourceRepository(FakeResourceRepository(resources: [bible]));
    getIt.unregister<BibleRepository>();
    getIt.registerSingleton<BibleRepository>(BibleRepository());

    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    addTearDown(viewModel.dispose);

    var notifications = 0;
    viewModel.addListener(() => notifications++);

    await viewModel.toggleBible(bible);
    await pumpEventQueue();

    expect(resourceService.acquiredIds, ['eng_ult']);
    expect(viewModel.isBibleSelected('eng_ult'), isTrue);
    expect(settings.occurrenceParallelBibles.value, ['eng_ult']);
    expect(
      viewModel.availableBibles.single.installableDetails?.installState,
      InstallState.installed,
    );
    expect(notifications, 2);

    await viewModel.toggleBible(installed);
    await pumpEventQueue();

    expect(viewModel.isBibleSelected('eng_ult'), isFalse);
    expect(settings.occurrenceParallelBibles.value, isEmpty);
    expect(notifications, 3);
  });

  test('declined or failed acquisition leaves selection unchanged', () async {
    final bible = _bible(
      id: 'eng_ult',
      installState: InstallState.notInstalled,
    );
    resourceService = FakeResourceService(
      acquireError: const ResourceAcquisitionDeclinedException(
        ResourceType.bible,
        'eng_ult',
      ),
    );
    useResourceService(resourceService);
    useResourceRepository(FakeResourceRepository(resources: [bible]));
    getIt.unregister<BibleRepository>();
    getIt.registerSingleton<BibleRepository>(BibleRepository());

    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    addTearDown(viewModel.dispose);

    var notifications = 0;
    viewModel.addListener(() => notifications++);

    await viewModel.toggleBible(bible);

    expect(viewModel.isBibleSelected('eng_ult'), isFalse);
    expect(settings.occurrenceParallelBibles.value, isEmpty);
    expect(notifications, 0);
  });

  test('in-flight command after dispose does not notify', () async {
    final bible = _bible(id: 'eng_ult');
    useResourceService(FakeResourceService());
    useResourceRepository(FakeResourceRepository(resources: [bible]));
    getIt.unregister<BibleRepository>();
    getIt.registerSingleton<BibleRepository>(BibleRepository());

    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    final gate = Completer<void>();
    resourceService.acquireGate = gate;

    var notifications = 0;
    viewModel.addListener(() => notifications++);

    final toggle = viewModel.toggleBible(bible);
    viewModel.dispose();
    gate.complete();
    await toggle;
    await Future<void>.delayed(Duration.zero);

    expect(notifications, 0);
  });
}
