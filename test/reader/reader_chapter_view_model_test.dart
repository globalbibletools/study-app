import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/bible_core/audio_query_service.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/word.dart';
import 'package:gbt/domains/bible_core/bible_query_service.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/reader/reader_chapter_view_model.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/domains/bible_core/original_text_query_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_audio_query_service.dart';
import '../fixtures/fake_bible_query_service.dart';
import '../fixtures/fake_resource_service.dart';
import '../fixtures/fake_resource_query_service.dart';

class _FakeOriginalTextQueryService implements OriginalTextQueryService {
  _FakeOriginalTextQueryService(this.wordsByChapter);

  final Map<(int, int), List<HebrewGreekWord>> wordsByChapter;
  final loadCounts = <(int, int), int>{};

  @override
  Future<List<HebrewGreekWord>> getChapter(int bookId, int chapter) async {
    final key = (bookId, chapter);
    loadCounts[key] = (loadCounts[key] ?? 0) + 1;
    return wordsByChapter[key] ?? const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<HebrewGreekWord> _words(int chapter, {int verse = 1}) => [
  HebrewGreekWord(
    id: '$chapter-$verse-1',
    reference: Reference(bookId: 1, chapter: chapter, verse: verse),
    text: 'בְּרֵאשִׁית',
  ),
  HebrewGreekWord(
    id: '$chapter-$verse-2',
    reference: Reference(bookId: 1, chapter: chapter, verse: verse),
    text: 'בָּרָא',
  ),
  HebrewGreekWord(
    id: '$chapter-$verse-3',
    reference: Reference(bookId: 1, chapter: chapter, verse: verse),
    text: 'אֱלֹהִים',
  ),
];

List<UsfmLine> _lines() => [
  UsfmLine(
    bookChapterVerse: 1001001,
    text: 'In the beginning God created the heavens and the earth.',
    format: ParagraphFormat.p,
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeOriginalTextQueryService originalTextQueryService;
  late FakeBibleQueryService queryService;
  late FakeResourceService resourceService;
  late FakeResourceQueryService resourceQueryService;
  late SettingsRepository settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    resourceQueryService = FakeResourceQueryService();
    getIt.registerSingleton<ResourceQueryService>(resourceQueryService);
    getIt.registerLazySingleton<ReaderSettingsViewModel>(
      () => ReaderSettingsViewModel(),
    );

    settings = SettingsRepository();
    await settings.init();
    await settings.currentBible.set('test_bible');

    originalTextQueryService = _FakeOriginalTextQueryService({
      (1, 2): _words(2, verse: 1),
    });
    queryService = FakeBibleQueryService(linesByChapter: {(1, 2): _lines()});
    resourceService = FakeResourceService();

    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<OriginalTextQueryService>(originalTextQueryService);
    getIt.registerSingleton<BibleQueryService>(queryService);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<BibleNavigation>(
      BibleNavigation.withCounts({(1, 1): 31, (1, 2): 25, (1, 3): 24}),
    );
    getIt.registerSingleton<AudioQueryService>(FakeAudioQueryService());
  });

  tearDown(() async {
    await getIt.reset();
  });

  group('Hebrew Greek chapter', () {
    test('loads once and reuses cached words on repeat load', () async {
      final viewModel = ReaderChapterViewModel();
      addTearDown(viewModel.dispose);

      await viewModel.loadHebrewGreek(1, 2);
      await viewModel.loadHebrewGreek(1, 2);

      expect(originalTextQueryService.loadCounts[(1, 2)], 1);
      expect(viewModel.hebrewGreekWords.value, hasLength(3));
      expect(viewModel.getVerseText(1), 'בְּרֵאשִׁית בָּרָא אֱלֹהִים');
    });

    test('does not publish results after disposal', () async {
      final viewModel = ReaderChapterViewModel();
      await viewModel.loadHebrewGreek(1, 2);
      final words = viewModel.hebrewGreekWords;
      viewModel.dispose();

      expect(() => words.addListener(() {}), throwsFlutterError);
    });
  });

  group('translation chapter', () {
    test('loads once and reuses cached lines on repeat load', () async {
      final viewModel = ReaderChapterViewModel();
      addTearDown(viewModel.dispose);

      await viewModel.loadTranslation(1, 2, bibleId: 'test_bible');
      await viewModel.loadTranslation(1, 2, bibleId: 'test_bible');

      expect(queryService.loadCounts[(1, 2)], 1);
      expect(viewModel.translation.value, hasLength(1));
      expect(queryService.requestedBibleIds, ['test_bible']);
      expect(resourceService.acquireCalls, 0);
    });

    test('reloads when a different bible id is requested', () async {
      final viewModel = ReaderChapterViewModel();
      addTearDown(viewModel.dispose);

      await viewModel.loadTranslation(1, 2, bibleId: 'first_bible');
      await viewModel.loadTranslation(1, 2, bibleId: 'second_bible');

      expect(queryService.loadCounts[(1, 2)], 2);
      expect(queryService.requestedBibleIds, ['first_bible', 'second_bible']);
    });

    test('invalidation forces a reload for the same bible id', () async {
      final viewModel = ReaderChapterViewModel();
      addTearDown(viewModel.dispose);

      await viewModel.loadTranslation(1, 2, bibleId: 'test_bible');
      expect(queryService.loadCounts[(1, 2)], 1);

      expect(viewModel.invalidateTranslation(bibleId: 'test_bible'), isTrue);
      expect(viewModel.translationNeedsReload, isTrue);

      await viewModel.loadTranslation(1, 2, bibleId: 'test_bible');
      expect(queryService.loadCounts[(1, 2)], 2);
      expect(viewModel.translationNeedsReload, isFalse);
    });

    test('invalidation ignores chapters that never requested translation', () {
      final viewModel = ReaderChapterViewModel();
      addTearDown(viewModel.dispose);

      expect(viewModel.invalidateTranslation(), isFalse);
      expect(viewModel.translationNeedsReload, isFalse);
    });

    test('reads text direction from the bible resource language', () async {
      resourceQueryService.textDirection = ResourceLanguageTextDirection.rtl;
      final viewModel = ReaderChapterViewModel();
      addTearDown(viewModel.dispose);

      await viewModel.loadTranslation(1, 2, bibleId: 'test_bible');

      expect(viewModel.textDirection, ResourceLanguageTextDirection.rtl);
    });

    test('acquires a missing bible and retries the queryService', () async {
      queryService.isMissing = (bibleId) =>
          !resourceService.acquiredIds.contains(bibleId);
      final viewModel = ReaderChapterViewModel();
      addTearDown(viewModel.dispose);

      await viewModel.loadTranslation(1, 2, bibleId: 'test_bible');

      expect(resourceService.acquireCalls, 1);
      expect(resourceService.acquiredIds, ['test_bible']);
      expect(resourceService.lastRespectDeclineCache, isFalse);
      expect(queryService.loadCounts[(1, 2)], 2);
      expect(viewModel.translation.value, hasLength(1));
    });

    test(
      'reports unavailable and retries after the resource is resolved',
      () async {
        var unavailableCalls = 0;
        final viewModel = ReaderChapterViewModel(
          onTranslationUnavailable: () => unavailableCalls++,
        );
        addTearDown(viewModel.dispose);
        queryService.missing = true;

        await viewModel.loadTranslation(1, 2, bibleId: 'test_bible');
        expect(viewModel.translation.value, isEmpty);
        expect(unavailableCalls, 1);
        expect(resourceService.acquireCalls, 1);
        expect(queryService.loadCounts[(1, 2)], 2);

        queryService.missing = false;
        await viewModel.loadTranslation(1, 2, bibleId: 'test_bible');

        expect(queryService.loadCounts[(1, 2)], 3);
        expect(viewModel.translation.value, hasLength(1));
        expect(unavailableCalls, 1);
      },
    );

    test('reports unavailable when acquisition is declined', () async {
      var unavailableCalls = 0;
      final viewModel = ReaderChapterViewModel(
        onTranslationUnavailable: () => unavailableCalls++,
      );
      addTearDown(viewModel.dispose);
      queryService.missing = true;
      resourceService.acquireError = const ResourceAcquisitionDeclinedException(
        ResourceType.bible,
        'test_bible',
      );

      await viewModel.loadTranslation(1, 2, bibleId: 'test_bible');

      expect(viewModel.translation.value, isEmpty);
      expect(unavailableCalls, 1);
      expect(resourceService.acquireCalls, 1);
      expect(queryService.loadCounts[(1, 2)], 1);
    });

    test('stale failed loads do not overwrite fresh translation', () async {
      var unavailableCalls = 0;
      final viewModel = ReaderChapterViewModel(
        onTranslationUnavailable: () => unavailableCalls++,
      );
      addTearDown(viewModel.dispose);
      final stale = Completer<List<UsfmLine>>();
      final fresh = Completer<List<UsfmLine>>();
      queryService.gates.addAll([stale, fresh]);

      final staleLoad = viewModel.loadTranslation(1, 2, bibleId: 'test_bible');
      await pumpEventQueue();
      final freshLoad = viewModel.loadTranslation(1, 2, bibleId: 'test_bible');
      await pumpEventQueue();

      fresh.complete(_lines());
      await freshLoad;
      expect(viewModel.translation.value, hasLength(1));
      expect(unavailableCalls, 0);

      stale.completeError(
        const ResourceAcquisitionFailedException(
          ResourceType.bible,
          'test_bible',
        ),
      );
      await staleLoad;
      expect(viewModel.translation.value, hasLength(1));
      expect(unavailableCalls, 0);
    });

    test('stale loads do not overwrite fresh unavailable state', () async {
      var unavailableCalls = 0;
      final viewModel = ReaderChapterViewModel(
        onTranslationUnavailable: () => unavailableCalls++,
      );
      addTearDown(viewModel.dispose);
      final stale = Completer<List<UsfmLine>>();
      final fresh = Completer<List<UsfmLine>>();
      queryService.gates.addAll([stale, fresh]);

      final staleLoad = viewModel.loadTranslation(1, 2, bibleId: 'test_bible');
      await pumpEventQueue();
      final freshLoad = viewModel.loadTranslation(1, 2, bibleId: 'test_bible');
      await pumpEventQueue();

      fresh.completeError(
        const ResourceAcquisitionFailedException(
          ResourceType.bible,
          'test_bible',
        ),
      );
      await freshLoad;
      expect(viewModel.translation.value, isEmpty);
      expect(unavailableCalls, 1);

      stale.complete(_lines());
      await staleLoad;
      expect(viewModel.translation.value, isEmpty);
      expect(unavailableCalls, 1);
    });
  });

  test('scroll back within the window reuses cached chapter state', () async {
    final reader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 1, chapter: 2, verse: 1),
    );
    addTearDown(reader.dispose);

    final chapter2 = reader.chapterViewModel(1, 2);
    await chapter2.loadHebrewGreek(1, 2);
    expect(originalTextQueryService.loadCounts[(1, 2)], 1);

    reader.navigateTo(const Reference(bookId: 1, chapter: 3, verse: 1));

    final again = reader.chapterViewModel(1, 2);
    expect(again, same(chapter2));
    await again.loadHebrewGreek(1, 2);

    expect(originalTextQueryService.loadCounts[(1, 2)], 1);
    expect(again.hebrewGreekWords.value, hasLength(3));
  });
}
