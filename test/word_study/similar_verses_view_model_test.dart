import 'dart:async';
import 'dart:io';
import 'dart:ui' show TextDirection;

import 'package:database_builder/database_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/data/bible_repository.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/word_study/similar_verses_view_model.dart';
import 'package:gbt/word_study/ui/verse_results_list.dart';
import 'package:gbt/design/components/windowed_list.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fakes.dart';

class _GatedResourceService extends FakeResourceService {
  _GatedResourceService({super.bibles});

  Completer<void>? gate;

  @override
  Future<List<Resource>> getResourcesByType(
    ResourceType resourceType, {
    bool includeRemoved = true,
    String? langCode,
  }) async {
    final pending = gate;
    if (pending != null) await pending.future;
    return super.getResourcesByType(
      resourceType,
      includeRemoved: includeRemoved,
      langCode: langCode,
    );
  }
}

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
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<HebrewGreekDatabase>(hebrewGreekDatabase);
    getIt.registerSingleton<ResourceService>(resourceService);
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

  test('create keeps translation load failures non-fatal', () async {
    resourceService.resourcesError = StateError('resource failure');

    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    addTearDown(viewModel.dispose);

    expect(viewModel.root, 'דּוֹד');
    final page = await _firstPage(viewModel);
    expect(page.items.map((result) => result.reference), [ruth417]);
    expect(viewModel.availableBibles, isEmpty);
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
    resourceService = FakeResourceService(
      bibles: [bible],
      existingIds: {'eng_ult'},
      language: ResourceLanguage(
        code: 'eng',
        name: 'English',
        textDirection: ResourceLanguageTextDirection.rtl,
      ),
    );
    getIt.unregister<ResourceService>();
    getIt.registerSingleton<ResourceService>(resourceService);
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
      resourceService = FakeResourceService(
        bibles: [bible],
        existingIds: {'eng_ult'},
        language: ResourceLanguage(
          code: 'eng',
          name: 'English',
          textDirection: ResourceLanguageTextDirection.ltr,
        ),
      );
      resourceService.localPaths['eng_ult'] = dbPath;
      getIt.unregister<ResourceService>();
      getIt.registerSingleton<ResourceService>(resourceService);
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
      resourceService = FakeResourceService(
        bibles: [bible],
        existingIds: {'eng_ult'},
      );
      getIt.unregister<ResourceService>();
      getIt.registerSingleton<ResourceService>(resourceService);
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

  test('toggleBible persists selection and refreshes resources', () async {
    final bible = _bible(
      id: 'eng_ult',
      name: 'Unlocked Literal Translation',
      installState: InstallState.notInstalled,
    );
    resourceService = FakeResourceService(bibles: [bible]);
    getIt.unregister<ResourceService>();
    getIt.registerSingleton<ResourceService>(resourceService);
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

    expect(resourceService.acquiredIds, ['eng_ult']);
    expect(viewModel.isBibleSelected('eng_ult'), isTrue);
    expect(settings.occurrenceParallelBibles.value, ['eng_ult']);
    expect(
      viewModel.availableBibles.single.installableDetails?.installState,
      InstallState.installed,
    );
    expect(notifications, 1);

    await viewModel.toggleBible(bible);

    expect(viewModel.isBibleSelected('eng_ult'), isFalse);
    expect(settings.occurrenceParallelBibles.value, isEmpty);
    expect(notifications, 2);
  });

  test('declined or failed acquisition leaves selection unchanged', () async {
    final bible = _bible(
      id: 'eng_ult',
      installState: InstallState.notInstalled,
    );
    resourceService = FakeResourceService(
      bibles: [bible],
      acquireFailure: const ResourceAcquisitionDeclinedException(
        ResourceType.bible,
        'eng_ult',
      ),
    );
    getIt.unregister<ResourceService>();
    getIt.registerSingleton<ResourceService>(resourceService);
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
    resourceService = _GatedResourceService(bibles: [bible]);
    getIt.unregister<ResourceService>();
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.unregister<BibleRepository>();
    getIt.registerSingleton<BibleRepository>(BibleRepository());

    final viewModel = await SimilarVersesViewModel.create(
      testWord,
      testStrongsCode,
    );
    final gate = Completer<void>();
    (resourceService as _GatedResourceService).gate = gate;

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
