import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/audio/audio_service.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/reader/reader_chapter_view_model.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/services/gloss/gloss_service.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_audio_service.dart';

class _FakeHebrewGreekDatabase implements HebrewGreekDatabase {
  _FakeHebrewGreekDatabase(this.wordsByChapter);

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

class _FakeBibleService implements BibleService {
  _FakeBibleService({required this.linesByChapter});

  final Map<(int, int), List<UsfmLine>> linesByChapter;
  final loadCounts = <(int, int), int>{};
  final requestedBibleIds = <String>[];
  final gates = <Completer<List<UsfmLine>>>[];
  bool missing = false;

  @override
  ResourceLanguageTextDirection get currentTextDirection =>
      ResourceLanguageTextDirection.ltr;

  @override
  void addBibleResourceChangeListener(BibleResourceChangeListener listener) {}

  @override
  void removeBibleResourceChangeListener(
    BibleResourceChangeListener listener,
  ) {}

  @override
  Future<bool> bibleExists(String bibleId) async => true;

  @override
  Future<List<UsfmLine>> getChapter(
    int bookId,
    int chapter, {
    required String bibleId,
    bool acquire = true,
  }) async {
    final key = (bookId, chapter);
    loadCounts[key] = (loadCounts[key] ?? 0) + 1;
    requestedBibleIds.add(bibleId);
    if (gates.isNotEmpty) return gates.removeAt(0).future;
    if (missing) {
      throw ResourceAcquisitionFailedException(ResourceType.bible, bibleId);
    }
    return linesByChapter[key] ?? const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGlossService implements GlossService {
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

  late _FakeHebrewGreekDatabase hebrewGreekDb;
  late _FakeBibleService bibleService;
  late SettingsRepository settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    getIt.registerLazySingleton<ReaderSettingsViewModel>(
      () => ReaderSettingsViewModel(),
    );

    settings = SettingsRepository();
    await settings.init();
    await settings.currentBible.set('test_bible');

    hebrewGreekDb = _FakeHebrewGreekDatabase({(1, 2): _words(2, verse: 1)});
    bibleService = _FakeBibleService(linesByChapter: {(1, 2): _lines()});

    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<HebrewGreekDatabase>(hebrewGreekDb);
    getIt.registerSingleton<GlossService>(_FakeGlossService());
    getIt.registerSingleton<BibleService>(bibleService);
    getIt.registerSingleton<BibleNavigation>(
      BibleNavigation.withCounts({(1, 1): 31, (1, 2): 25, (1, 3): 24}),
    );
    getIt.registerSingleton<AudioService>(FakeAudioService());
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

      expect(hebrewGreekDb.loadCounts[(1, 2)], 1);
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

      expect(bibleService.loadCounts[(1, 2)], 1);
      expect(viewModel.translation.value, hasLength(1));
      expect(bibleService.requestedBibleIds, ['test_bible']);
    });

    test('reloads when a different bible id is requested', () async {
      final viewModel = ReaderChapterViewModel();
      addTearDown(viewModel.dispose);

      await viewModel.loadTranslation(1, 2, bibleId: 'first_bible');
      await viewModel.loadTranslation(1, 2, bibleId: 'second_bible');

      expect(bibleService.loadCounts[(1, 2)], 2);
      expect(bibleService.requestedBibleIds, ['first_bible', 'second_bible']);
    });

    test('invalidation forces a reload for the same bible id', () async {
      final viewModel = ReaderChapterViewModel();
      addTearDown(viewModel.dispose);

      await viewModel.loadTranslation(1, 2, bibleId: 'test_bible');
      expect(bibleService.loadCounts[(1, 2)], 1);

      expect(viewModel.invalidateTranslation(bibleId: 'test_bible'), isTrue);
      expect(viewModel.translationNeedsReload, isTrue);

      await viewModel.loadTranslation(1, 2, bibleId: 'test_bible');
      expect(bibleService.loadCounts[(1, 2)], 2);
      expect(viewModel.translationNeedsReload, isFalse);
    });

    test('invalidation ignores chapters that never requested translation', () {
      final viewModel = ReaderChapterViewModel();
      addTearDown(viewModel.dispose);

      expect(viewModel.invalidateTranslation(), isFalse);
      expect(viewModel.translationNeedsReload, isFalse);
    });

    test(
      'reports unavailable and retries after the resource is resolved',
      () async {
        var unavailableCalls = 0;
        final viewModel = ReaderChapterViewModel(
          onTranslationUnavailable: () => unavailableCalls++,
        );
        addTearDown(viewModel.dispose);
        bibleService.missing = true;

        await viewModel.loadTranslation(1, 2, bibleId: 'test_bible');
        expect(viewModel.translation.value, isEmpty);
        expect(unavailableCalls, 1);

        bibleService.missing = false;
        await viewModel.loadTranslation(1, 2, bibleId: 'test_bible');

        expect(bibleService.loadCounts[(1, 2)], 2);
        expect(viewModel.translation.value, hasLength(1));
        expect(unavailableCalls, 1);
      },
    );

    test('stale failed loads do not overwrite fresh translation', () async {
      var unavailableCalls = 0;
      final viewModel = ReaderChapterViewModel(
        onTranslationUnavailable: () => unavailableCalls++,
      );
      addTearDown(viewModel.dispose);
      final stale = Completer<List<UsfmLine>>();
      final fresh = Completer<List<UsfmLine>>();
      bibleService.gates.addAll([stale, fresh]);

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
      bibleService.gates.addAll([stale, fresh]);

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
    expect(hebrewGreekDb.loadCounts[(1, 2)], 1);

    reader.navigateTo(const Reference(bookId: 1, chapter: 3, verse: 1));

    final again = reader.chapterViewModel(1, 2);
    expect(again, same(chapter2));
    await again.loadHebrewGreek(1, 2);

    expect(hebrewGreekDb.loadCounts[(1, 2)], 1);
    expect(again.hebrewGreekWords.value, hasLength(3));
  });
}
