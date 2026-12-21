import 'dart:ui' show TextDirection;

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/app_state.dart';
import 'package:gbt/audio/audio_service.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/services/app_guide/app_guide_manager.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/services/download/download.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/home/home_manager.dart';

import '../../fixtures/bible_navigation_fixture.dart';
import '../../fixtures/fake_audio_service.dart';

import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/ui/home/word_details_dialog/dialog_manager.dart';
import 'package:gbt/ui/home/word_details_dialog/similar_verses/similar_verses_page.dart';
import 'package:scripture/scripture.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeResourceService implements ResourceService {
  @override
  void addResourceChangeListener(
    ResourceType type,
    void Function(ResourceType type, String id) listener,
  ) {}
  @override
  void removeResourceChangeListener(
    ResourceType type,
    void Function(ResourceType type, String id) listener,
  ) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeDownloadService implements DownloadService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeBibleService implements BibleService {
  @override
  ResourceLanguageTextDirection get currentTextDirection =>
      ResourceLanguageTextDirection.ltr;
  @override
  String? get currentBibleId => 'test_bible';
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
    void Function(String bibleId)? onDatabaseMissing,
  }) async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeReadingSessionViewModel implements ReadingSessionViewModel {
  bool disposed = false;
  void Function(Reference)? navigationTarget;
  @override
  void attachNavigationTarget(void Function(Reference)? navigateTo) {
    navigationTarget = navigateTo;
  }

  @override
  void dispose() {
    disposed = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAppGuideManager implements AppGuideManager {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomeManager Context Navigation & Pill Lifecycle', () {
    late HomeManager homeManager;
    late FakeReadingSessionViewModel readingSession;
    late bool homeManagerDisposed;

    setUp(() async {
      homeManagerDisposed = false;
      SharedPreferences.setMockInitialValues({});
      await getIt.reset();

      final settings = UserSettings();
      await settings.init();
      getIt.registerSingleton<UserSettings>(settings);
      getIt.registerSingleton<DownloadService>(FakeDownloadService());
      getIt.registerSingleton<ResourceService>(FakeResourceService());
      getIt.registerSingleton<AudioService>(FakeAudioService());
      getIt.registerSingleton<BibleService>(FakeBibleService());
      readingSession = FakeReadingSessionViewModel();
      getIt.registerSingleton<ReadingSessionViewModel>(readingSession);
      getIt.registerSingleton<AppGuideManager>(FakeAppGuideManager());
      getIt.registerSingleton<BibleNavigation>(createTestBibleNavigation());
      getIt.registerSingleton<AppState>(AppState());

      homeManager = HomeManager();
      getIt.registerSingleton<HomeManager>(homeManager);
    });

    tearDown(() {
      if (!homeManagerDisposed) {
        homeManager.dispose();
      }
    });

    test('construction seeds a chapter-top interval', () {
      final position = homeManager.reader.position!;
      const chapterTop = Anchor(
        Reference(bookId: 1, chapter: 1, verse: 1),
        AnchorEnd.start,
      );
      expect(position.from, chapterTop);
      expect(position.to, chapterTop);
      expect(position.t, 0);
      expect(
        homeManager.reader.displayReference,
        const Reference(bookId: 1, chapter: 1, verse: 1),
      );
    });

    test('navigateTo seeds an interval ending at the new chapter', () {
      homeManager.reader.navigateTo(
        const Reference(bookId: 1, chapter: 2, verse: 1),
      );

      final position = homeManager.reader.position!;
      const chapterTop = Anchor(
        Reference(bookId: 1, chapter: 2, verse: 1),
        AnchorEnd.start,
      );
      expect(position.from, chapterTop);
      expect(position.to, chapterTop);
      expect(
        homeManager.reader.displayReference,
        const Reference(bookId: 1, chapter: 2, verse: 1),
      );
    });

    test(
      'jumpToContextReference updates searchContextNotifier and currentReference',
      () {
        const targetRef = Reference(bookId: 8, chapter: 4, verse: 17);
        const word = WordDetails(
          word: 'דָּוִד',
          gloss: 'David',
          glossIsAi: false,
          glossTextDirection: TextDirection.ltr,
          strongsCode: 'H1732',
          grammar: 'Np-ms',
        );

        final context = OccurrenceSearchContext(
          word: word,
          searchType: SearchType.root,
          anchorReference: targetRef,
        );

        homeManager.jumpToContextReference(context);

        expect(homeManager.searchContextNotifier.value, equals(context));
        expect(homeManager.reader.currentReference, equals(targetRef));
        expect(
          homeManager.reader.anchor.value,
          equals(const Reference(bookId: 8, chapter: 4, verse: 1)),
        );
      },
    );

    test(
      'jumpToContextReference across different books switches bookId and chapter',
      () {
        homeManager.reader.navigateTo(
          const Reference(bookId: 1, chapter: 1, verse: 1),
        );

        const targetRef = Reference(bookId: 19, chapter: 23, verse: 1);
        const word = WordDetails(
          word: 'מִזְמוֹר',
          gloss: 'Psalm',
          glossIsAi: false,
          glossTextDirection: TextDirection.ltr,
          strongsCode: 'H4210',
          grammar: 'Nc-ms',
        );

        final context = OccurrenceSearchContext(
          word: word,
          searchType: SearchType.exact,
          anchorReference: targetRef,
        );

        homeManager.jumpToContextReference(context);

        expect(homeManager.reader.currentReference!.bookId, 19);
        expect(homeManager.reader.currentReference!.chapter, 23);
        expect(homeManager.reader.currentReference!.verse, 1);
        expect(homeManager.reader.anchor.value, equals(targetRef));
      },
    );

    test('clearSearchContext resets searchContextNotifier to null', () {
      const targetRef = Reference(bookId: 8, chapter: 4, verse: 17);
      const word = WordDetails(
        word: 'דָּוִד',
        gloss: 'David',
        glossIsAi: false,
        glossTextDirection: TextDirection.ltr,
        strongsCode: 'H1732',
        grammar: 'Np-ms',
      );

      homeManager.jumpToContextReference(
        OccurrenceSearchContext(
          word: word,
          searchType: SearchType.root,
          anchorReference: targetRef,
        ),
      );

      expect(homeManager.searchContextNotifier.value, isNotNull);

      homeManager.clearSearchContext();
      expect(homeManager.searchContextNotifier.value, isNull);
    });

    test('navigateTo clears active search context', () {
      const targetRef = Reference(bookId: 8, chapter: 4, verse: 17);
      const word = WordDetails(
        word: 'דָּוִד',
        gloss: 'David',
        glossIsAi: false,
        glossTextDirection: TextDirection.ltr,
        strongsCode: 'H1732',
        grammar: 'Np-ms',
      );

      homeManager.jumpToContextReference(
        OccurrenceSearchContext(
          word: word,
          searchType: SearchType.root,
          anchorReference: targetRef,
        ),
      );

      expect(homeManager.searchContextNotifier.value, isNotNull);

      // User selects a different chapter from AppBar
      homeManager.reader.navigateTo(
        const Reference(bookId: 8, chapter: 2, verse: 1),
      );
      expect(homeManager.searchContextNotifier.value, isNull);
    });

    test('hard navigation dismisses the word study session', () {
      homeManager.startWordStudy(wordId: 'w1', isRtl: true);
      expect(homeManager.wordStudySessionNotifier.value, isNotNull);

      homeManager.reader.navigateTo(
        const Reference(bookId: 1, chapter: 2, verse: 1),
      );

      expect(homeManager.wordStudySessionNotifier.value, isNull);
    });

    test('soft reference changes do not dismiss the word study session', () {
      homeManager.startWordStudy(wordId: 'w1', isRtl: true);

      homeManager.reader.seekTo(
        const Reference(bookId: 1, chapter: 2, verse: 4),
      );

      expect(homeManager.wordStudySessionNotifier.value, isNotNull);
    });

    test('scroll reports do not dismiss the word study session', () {
      homeManager.startWordStudy(wordId: 'w1', isRtl: true);
      const ref = Reference(bookId: 1, chapter: 2, verse: 4);
      final anchor = Anchor(ref, AnchorEnd.start);

      homeManager.reader.setActiveSource('panel');
      homeManager.reader.reportPosition(
        'panel',
        SyncPosition(anchor, anchor, 0.0),
        display: ref,
      );

      expect(homeManager.wordStudySessionNotifier.value, isNotNull);
    });

    testWidgets('jumpToContextReference seeks the sync controller', (
      tester,
    ) async {
      const targetRef = Reference(bookId: 8, chapter: 4, verse: 17);
      const word = WordDetails(
        word: 'דָּוִד',
        gloss: 'David',
        glossIsAi: false,
        glossTextDirection: TextDirection.ltr,
        strongsCode: 'H1732',
        grammar: 'Np-ms',
      );

      final context = OccurrenceSearchContext(
        word: word,
        searchType: SearchType.root,
        anchorReference: targetRef,
      );

      homeManager.jumpToContextReference(context);

      final position = homeManager.reader.position!;
      const target = Anchor(targetRef, AnchorEnd.start);
      expect(position.from, target);
      expect(position.to, target);
      expect(position.t, 0);
      expect(homeManager.reader.displayReference, targetRef);
      expect(homeManager.reader.lastUpdateIsSeek, isTrue);
      expect(homeManager.reader.flashedReference.value, targetRef);

      // Let the flash timer clear so this test leaves no pending timer.
      await tester.pump(const Duration(milliseconds: 1500));
      expect(homeManager.reader.flashedReference.value, isNull);
    });

    test('startWordStudy captures originalReference and creates session', () {
      homeManager.reader.navigateTo(
        const Reference(bookId: 1, chapter: 12, verse: 1),
      );

      homeManager.startWordStudy(wordId: 'w1', isRtl: true);

      final session = homeManager.wordStudySessionNotifier.value;
      expect(session, isNotNull);
      expect(session!.wordId, 'w1');
      expect(session.isRtl, isTrue);
      expect(
        session.originalReference,
        const Reference(bookId: 1, chapter: 12, verse: 1),
      );
      expect(session.isOverlayVisible, isTrue);
    });

    test('setWordStudyOverlayVisible toggles isOverlayVisible', () {
      homeManager.startWordStudy(wordId: 'w1', isRtl: true);
      final session = homeManager.wordStudySessionNotifier.value!;

      expect(session.isOverlayVisible, isTrue);

      homeManager.setWordStudyOverlayVisible(false);
      expect(session.isOverlayVisible, isFalse);

      homeManager.setWordStudyOverlayVisible(true);
      expect(session.isOverlayVisible, isTrue);
    });

    test(
      'dismissWordStudySession(keepCurrentLocation: false) restores originalReference',
      () {
        homeManager.reader.navigateTo(
          const Reference(bookId: 1, chapter: 12, verse: 1),
        );
        homeManager.startWordStudy(wordId: 'w1', isRtl: true);

        // User jumps to a different reference to preview
        const previewRef = Reference(bookId: 8, chapter: 4, verse: 17);
        const word = WordDetails(
          word: 'דָּוִד',
          gloss: 'David',
          glossIsAi: false,
          glossTextDirection: TextDirection.ltr,
          strongsCode: 'H1732',
          grammar: 'Np-ms',
        );
        homeManager.jumpToContextReference(
          const OccurrenceSearchContext(
            word: word,
            searchType: SearchType.root,
            anchorReference: previewRef,
          ),
        );

        expect(homeManager.reader.currentReference, equals(previewRef));

        // User dismisses dialog (keepCurrentLocation: false)
        homeManager.dismissWordStudySession(keepCurrentLocation: false);

        expect(homeManager.wordStudySessionNotifier.value, isNull);
        expect(homeManager.searchContextNotifier.value, isNull);
        // Reader restored to original location!
        expect(
          homeManager.reader.currentReference,
          const Reference(bookId: 1, chapter: 12, verse: 1),
        );
        expect(
          homeManager.reader.anchor.value,
          const Reference(bookId: 1, chapter: 12, verse: 1),
        );
        // Word is flashed upon returning!
        expect(homeManager.flashedWordIdNotifier.value, 'w1');
      },
    );

    testWidgets(
      'flashWord sets flashedWordId and clears it after 1.5 seconds',
      (tester) async {
        homeManager.flashWord('w1');

        expect(homeManager.flashedWordIdNotifier.value, 'w1');

        await tester.pump(const Duration(milliseconds: 1000));
        expect(homeManager.flashedWordIdNotifier.value, 'w1');

        await tester.pump(const Duration(milliseconds: 600));
        expect(homeManager.flashedWordIdNotifier.value, isNull);
      },
    );

    test(
      'dismissWordStudySession(keepCurrentLocation: true) stays at current location',
      () {
        homeManager.reader.navigateTo(
          const Reference(bookId: 1, chapter: 12, verse: 1),
        );
        homeManager.startWordStudy(wordId: 'w1', isRtl: true);

        // User jumps to preview
        const previewRef = Reference(bookId: 8, chapter: 4, verse: 17);
        const word = WordDetails(
          word: 'דָּוִד',
          gloss: 'David',
          glossIsAi: false,
          glossTextDirection: TextDirection.ltr,
          strongsCode: 'H1732',
          grammar: 'Np-ms',
        );
        homeManager.jumpToContextReference(
          const OccurrenceSearchContext(
            word: word,
            searchType: SearchType.root,
            anchorReference: previewRef,
          ),
        );

        expect(homeManager.reader.currentReference, equals(previewRef));

        // User taps 'x' on return pill (keepCurrentLocation: true)
        homeManager.dismissWordStudySession(keepCurrentLocation: true);

        expect(homeManager.wordStudySessionNotifier.value, isNull);
        expect(homeManager.searchContextNotifier.value, isNull);
        // Reader stays at previewed location!
        expect(homeManager.reader.currentReference, equals(previewRef));
      },
    );

    test('dispose leaves the shared reading session alive', () {
      homeManager.dispose();
      homeManagerDisposed = true;

      expect(readingSession.disposed, isFalse);
    });
  });
}
