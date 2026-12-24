import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/audio/audio_service.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/resources/resource_language.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:scripture/scripture.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_audio_service.dart';
import '../ui/home/common/fake_user_settings.dart';

const _verse = Reference(bookId: 1, chapter: 2, verse: 4);

SyncPosition _positionFor(Reference ref, {double t = 0}) {
  final anchor = Anchor(ref, AnchorEnd.start);
  return SyncPosition(anchor, anchor, t);
}

class _FakeBibleService implements BibleService {
  final requestedBibleIds = <String>[];
  final listeners = <BibleResourceChangeListener>[];
  int addListenerCalls = 0;
  int removeListenerCalls = 0;
  bool bibleExistsResult = true;

  void emitBibleResourceChanged(String bibleId) {
    for (final listener in List.of(listeners)) {
      listener(bibleId);
    }
  }

  @override
  ResourceLanguageTextDirection get currentTextDirection =>
      ResourceLanguageTextDirection.ltr;

  @override
  void addBibleResourceChangeListener(BibleResourceChangeListener listener) {
    addListenerCalls++;
    listeners.add(listener);
  }

  @override
  void removeBibleResourceChangeListener(BibleResourceChangeListener listener) {
    removeListenerCalls++;
    listeners.remove(listener);
  }

  @override
  Future<bool> bibleExists(String bibleId) async => bibleExistsResult;

  @override
  Future<List<UsfmLine>> getChapter(
    int bookId,
    int chapter, {
    required String bibleId,
    bool acquire = true,
  }) async {
    requestedBibleIds.add(bibleId);
    return [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeReadingSessionViewModel extends Fake
    implements ReadingSessionViewModel {
  void Function(Reference)? navigationTarget;
  bool disposed = false;

  @override
  void attachNavigationTarget(void Function(Reference)? navigateTo) {
    navigationTarget = navigateTo;
  }

  @override
  void dispose() {
    disposed = true;
  }
}

void main() {
  late FakeUserSettings settings;
  late _FakeBibleService bibleService;
  late _FakeReadingSessionViewModel session;
  late ReaderViewModel viewModel;

  setUp(() async {
    await getIt.reset();
    getIt.registerSingleton<BibleNavigation>(BibleNavigation.withCounts({}));
    getIt.registerSingleton<AudioService>(FakeAudioService());
    bibleService = _FakeBibleService();
    getIt.registerSingleton<BibleService>(bibleService);
    settings = FakeUserSettings();
    getIt.registerSingleton<UserSettings>(settings);
    session = _FakeReadingSessionViewModel();
    viewModel = ReaderViewModel.root(settings: settings, session: session);
  });

  tearDown(() async {
    viewModel.dispose();
    await getIt.reset();
  });

  group('construction', () {
    test('restores the saved chapter at the chapter top', () {
      settings = FakeUserSettings(bookId: 19, chapter: 23);
      final restored = ReaderViewModel.root(
        settings: settings,
        session: session,
      );
      addTearDown(restored.dispose);

      const ref = Reference(bookId: 19, chapter: 23, verse: 1);
      expect(restored.position, _positionFor(ref));
      expect(restored.displayReference, ref);
      expect(restored.currentReference, ref);
      expect(restored.anchor.value, ref);
      expect(settings.saveCalls, 0);
    });

    test('restores the saved verse', () {
      settings = FakeUserSettings(bookId: 19, chapter: 23, verse: 5);
      final restored = ReaderViewModel.root(
        settings: settings,
        session: session,
      );
      addTearDown(restored.dispose);

      const ref = Reference(bookId: 19, chapter: 23, verse: 5);
      expect(restored.position, _positionFor(ref));
      expect(restored.displayReference, ref);
      expect(restored.currentReference, ref);
      expect(restored.anchor.value, ref);
      expect(restored.lastUpdateIsSeek, isTrue);
      expect(settings.saveCalls, 0);
    });

    test('root attaches its navigation target and dispose clears it', () {
      final localSession = _FakeReadingSessionViewModel();
      final reader = ReaderViewModel.root(
        settings: settings,
        session: localSession,
      );

      expect(localSession.navigationTarget, isNotNull);
      localSession.navigationTarget!(_verse);
      expect(reader.currentReference, _verse);

      reader.dispose();
      expect(localSession.navigationTarget, isNull);
    });
  });

  group('current Bible', () {
    test('seeds from settings and follows the settings stream', () async {
      final seeded = FakeUserSettings(currentBible: 'seeded_bible');
      final reader = ReaderViewModel.root(settings: seeded, session: session);
      addTearDown(reader.dispose);

      expect(reader.currentBible, 'seeded_bible');

      var notifications = 0;
      reader.addListener(() => notifications++);

      await seeded.setCurrentBible('next_bible');
      await pumpEventQueue();

      expect(reader.currentBible, 'next_bible');
      expect(notifications, 1);

      await seeded.setCurrentBible('next_bible');
      await pumpEventQueue();

      expect(reader.currentBible, 'next_bible');
      expect(notifications, 1);
    });

    test(
      'change invalidates only chapters that requested translation',
      () async {
        final requested = viewModel.chapterViewModel(1, 1);
        final unrequested = viewModel.chapterViewModel(1, 2);
        await requested.loadTranslation(1, 1, bibleId: 'eng_bsb');

        await settings.setCurrentBible('spa_blm');
        await pumpEventQueue();

        expect(viewModel.currentBible, 'spa_blm');
        expect(requested.translationNeedsReload, isTrue);
        expect(unrequested.translationNeedsReload, isFalse);
        expect(bibleService.requestedBibleIds, ['eng_bsb']);
      },
    );

    test(
      'reloadChaptersForBible invalidates matching requested chapters',
      () async {
        final matching = viewModel.chapterViewModel(1, 1);
        final other = viewModel.chapterViewModel(1, 2);
        await matching.loadTranslation(1, 1, bibleId: 'eng_bsb');
        await other.loadTranslation(1, 2, bibleId: 'spa_blm');

        viewModel.reloadChaptersForBible('eng_bsb');

        expect(matching.translationNeedsReload, isTrue);
        expect(other.translationNeedsReload, isFalse);
      },
    );

    test('root attaches the Bible resource listener until dispose', () {
      final localSession = _FakeReadingSessionViewModel();
      final addsBefore = bibleService.addListenerCalls;
      final removesBefore = bibleService.removeListenerCalls;
      final reader = ReaderViewModel.root(
        settings: settings,
        session: localSession,
      );

      expect(bibleService.addListenerCalls, addsBefore + 1);
      expect(bibleService.listeners, hasLength(addsBefore + 1));

      reader.dispose();

      expect(bibleService.removeListenerCalls, removesBefore + 1);
      expect(bibleService.listeners, hasLength(addsBefore));
      expect(localSession.disposed, isFalse);
    });

    test('resource changes reload matching current Bible chapters', () async {
      final chapter = viewModel.chapterViewModel(1, 1);
      await chapter.loadTranslation(1, 1, bibleId: settings.currentBible);

      bibleService.emitBibleResourceChanged('other_bible');
      await pumpEventQueue();
      expect(chapter.translationNeedsReload, isFalse);

      bibleService.emitBibleResourceChanged(settings.currentBible);
      await pumpEventQueue();
      expect(chapter.translationNeedsReload, isTrue);
    });

    test('a missing current Bible clears the setting', () async {
      final localSettings = FakeUserSettings(currentBible: 'missing_bible');
      final reader = ReaderViewModel.root(
        settings: localSettings,
        session: _FakeReadingSessionViewModel(),
      );
      addTearDown(reader.dispose);
      bibleService.bibleExistsResult = false;

      bibleService.emitBibleResourceChanged('missing_bible');
      await pumpEventQueue();

      expect(localSettings.currentBible, UserSettings.defaultCurrentBible);
    });
  });

  group('ephemeral', () {
    test('starts at the given reference without touching settings', () {
      final reader = ReaderViewModel.ephemeral(initialReference: _verse);
      addTearDown(reader.dispose);

      expect(reader.position, _positionFor(_verse));
      expect(reader.displayReference, _verse);
      expect(reader.currentReference, _verse);
      expect(reader.anchor.value, _verse);
      expect(reader.lastUpdateIsSeek, isTrue);
    });

    test('does not attach the Bible resource listener', () {
      final addsBefore = bibleService.addListenerCalls;
      final removesBefore = bibleService.removeListenerCalls;
      final reader = ReaderViewModel.ephemeral(initialReference: _verse);

      expect(bibleService.addListenerCalls, addsBefore);

      reader.dispose();

      expect(bibleService.removeListenerCalls, removesBefore);
    });

    test(
      'never persists navigation, seeks, reports, or audio follows',
      () async {
        final reader = ReaderViewModel.ephemeral(initialReference: _verse);
        addTearDown(reader.dispose);

        reader.navigateTo(const Reference(bookId: 1, chapter: 3, verse: 2));
        reader.seekTo(const Reference(bookId: 1, chapter: 3, verse: 3));
        reader.setActiveSource('panel');
        reader.reportPosition(
          'panel',
          _positionFor(const Reference(bookId: 1, chapter: 3, verse: 4)),
          display: const Reference(bookId: 1, chapter: 3, verse: 4),
        );
        expect(
          reader.currentReference,
          const Reference(bookId: 1, chapter: 3, verse: 4),
        );
        reader.clearActiveSource();
        reader.audioPlayerViewModel.reference.value = const Reference(
          bookId: 1,
          chapter: 3,
          verse: 5,
        );
        await reader.persistCurrentChapter();

        expect(
          reader.currentReference,
          const Reference(bookId: 1, chapter: 3, verse: 5),
        );
        expect(settings.saveCalls, 0);
      },
    );

    testWidgets('scroll reports schedule no persistence timer', (tester) async {
      final reader = ReaderViewModel.ephemeral(initialReference: _verse);
      addTearDown(reader.dispose);

      reader.setActiveSource('panel');
      const nextVerse = Reference(bookId: 1, chapter: 2, verse: 5);
      reader.reportPosition(
        'panel',
        _positionFor(nextVerse),
        display: nextVerse,
      );

      expect(reader.currentReference, nextVerse);
    });
  });

  group('navigateTo', () {
    test('writes position, display and anchor, and persists the reference', () {
      viewModel.navigateTo(_verse);

      expect(viewModel.position, _positionFor(_verse));
      expect(viewModel.displayReference, _verse);
      expect(viewModel.currentReference, _verse);
      expect(
        viewModel.anchor.value,
        const Reference(bookId: 1, chapter: 2, verse: 1),
      );
      expect(settings.currentReference, _verse);
      expect(settings.saveCalls, 1);
    });

    test('keeps the anchor when the chapter does not change', () {
      viewModel.navigateTo(_verse);
      viewModel.navigateTo(const Reference(bookId: 1, chapter: 2, verse: 9));

      expect(
        viewModel.anchor.value,
        const Reference(bookId: 1, chapter: 2, verse: 1),
      );
    });

    test('clears the active source so manual navigation supersedes a drag', () {
      viewModel.setActiveSource('panel');

      viewModel.navigateTo(_verse);

      expect(viewModel.isSourceActive('panel'), isFalse);
      expect(viewModel.currentReference, _verse);
    });

    test('dedupes the same verse and persists when the verse changes', () {
      viewModel.navigateTo(_verse);
      expect(settings.saveCalls, 1);

      viewModel.navigateTo(_verse);
      expect(settings.saveCalls, 1);

      viewModel.navigateTo(const Reference(bookId: 1, chapter: 2, verse: 9));
      expect(
        settings.currentReference,
        const Reference(bookId: 1, chapter: 2, verse: 9),
      );
      expect(settings.saveCalls, 2);

      viewModel.navigateTo(const Reference(bookId: 1, chapter: 3, verse: 1));
      expect(settings.saveCalls, 3);
    });
  });

  group('seekTo', () {
    test('writes a verse-interval position and display reference', () {
      viewModel.seekTo(_verse);

      expect(viewModel.position, _positionFor(_verse));
      expect(viewModel.displayReference, _verse);
      expect(viewModel.lastUpdateIsSeek, isTrue);
      expect(viewModel.lastUpdateAnimated, isFalse);
    });

    test('clears the active source so manual seeks supersede a drag', () {
      viewModel.setActiveSource('panel');

      viewModel.seekTo(_verse);

      expect(viewModel.isSourceActive('panel'), isFalse);
      expect(viewModel.position, _positionFor(_verse));
    });

    test('audio follows are ignored while a panel is the active source', () {
      final seeded = viewModel.position;
      final audioReference = viewModel.audioPlayerViewModel.reference;
      viewModel.setActiveSource('panel');

      audioReference.value = _verse;

      expect(viewModel.position, seeded);
      expect(viewModel.isSourceActive('panel'), isTrue);

      viewModel.clearActiveSource();
      const nextVerse = Reference(bookId: 1, chapter: 2, verse: 5);
      audioReference.value = nextVerse;

      expect(viewModel.position, _positionFor(nextVerse));
      expect(viewModel.lastUpdateAnimated, isTrue);
    });

    test('persists the target reference including the verse', () {
      viewModel.seekTo(_verse);
      expect(settings.currentReference, _verse);
      expect(settings.saveCalls, 1);
    });

    test('audio reference changes persist the verse', () {
      final audio = viewModel.audioPlayerViewModel.reference;

      audio.value = _verse;

      expect(settings.currentReference, _verse);
      expect(settings.saveCalls, 1);
    });

    test('leader reports clear the seek flags', () {
      viewModel.seekTo(_verse, animated: true);
      viewModel.setActiveSource('panel');

      viewModel.reportPosition('panel', _positionFor(_verse), display: _verse);

      expect(viewModel.lastUpdateIsSeek, isFalse);
      expect(viewModel.lastUpdateAnimated, isFalse);
    });
  });

  group('reportPosition', () {
    test('reports from a non-active source are ignored', () {
      final seeded = viewModel.position;
      viewModel.setActiveSource('leader');
      final position = _positionFor(_verse);

      viewModel.reportPosition('follower', position, display: _verse);
      expect(viewModel.position, seeded);

      viewModel.reportPosition('leader', position, display: _verse);
      expect(viewModel.position, position);
    });

    test('leader reports expose the display reference', () {
      viewModel.setActiveSource('panel');
      viewModel.reportPosition('panel', _positionFor(_verse), display: _verse);

      expect(viewModel.displayReference, _verse);
    });

    test('never changes the navigation anchor', () {
      viewModel.navigateTo(const Reference(bookId: 1, chapter: 1, verse: 1));
      final originalAnchor = viewModel.anchor.value;

      viewModel.setActiveSource('panel');
      viewModel.reportPosition(
        'panel',
        _positionFor(const Reference(bookId: 1, chapter: 2, verse: 4)),
        display: const Reference(bookId: 1, chapter: 2, verse: 4),
      );

      expect(viewModel.anchor.value, originalAnchor);
    });

    testWidgets(
      'updates live state immediately and persists after the debounce',
      (tester) async {
        viewModel.setActiveSource('panel');
        viewModel.reportPosition(
          'panel',
          _positionFor(_verse),
          display: _verse,
        );

        expect(viewModel.position, _positionFor(_verse));
        expect(viewModel.displayReference, _verse);
        expect(viewModel.currentReference, _verse);
        expect(settings.saveCalls, 0);

        await tester.pump(const Duration(milliseconds: 300));
        expect(settings.saveCalls, 0);

        await tester.pump(const Duration(milliseconds: 100));
        expect(settings.currentReference, _verse);
        expect(settings.saveCalls, 1);
      },
    );

    testWidgets('coalesces scroll reports to the latest reference', (
      tester,
    ) async {
      viewModel.setActiveSource('panel');
      viewModel.reportPosition('panel', _positionFor(_verse), display: _verse);
      await tester.pump(const Duration(milliseconds: 300));
      expect(settings.saveCalls, 0);

      const nextVerse = Reference(bookId: 1, chapter: 2, verse: 5);
      viewModel.reportPosition(
        'panel',
        _positionFor(nextVerse),
        display: nextVerse,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(settings.saveCalls, 0);

      await tester.pump(const Duration(milliseconds: 100));
      expect(settings.currentReference, nextVerse);
      expect(settings.saveCalls, 1);
    });

    testWidgets('dedupes the same verse and persists when the verse changes', (
      tester,
    ) async {
      viewModel.setActiveSource('panel');
      viewModel.reportPosition('panel', _positionFor(_verse), display: _verse);
      await tester.pump(const Duration(milliseconds: 400));
      expect(settings.saveCalls, 1);

      // A different scroll position in the same verse is still a new report,
      // but it should not write settings again.
      viewModel.reportPosition(
        'panel',
        _positionFor(_verse, t: 0.25),
        display: _verse,
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(settings.saveCalls, 1);

      const nextVerse = Reference(bookId: 1, chapter: 2, verse: 5);
      viewModel.reportPosition(
        'panel',
        _positionFor(nextVerse),
        display: nextVerse,
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(settings.currentReference, nextVerse);
      expect(settings.saveCalls, 2);
    });

    testWidgets(
      'keeps the anchor chapter-scoped while persisting verse reports',
      (tester) async {
        viewModel.navigateTo(const Reference(bookId: 1, chapter: 2, verse: 1));
        viewModel.setActiveSource('panel');

        viewModel.reportPosition(
          'panel',
          _positionFor(_verse),
          display: _verse,
        );

        expect(
          viewModel.anchor.value,
          const Reference(bookId: 1, chapter: 2, verse: 1),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(settings.currentReference, _verse);
      },
    );

    testWidgets('dispose cancels and flushes the pending persist', (
      tester,
    ) async {
      final localSettings = FakeUserSettings();
      final local = ReaderViewModel.root(
        settings: localSettings,
        session: _FakeReadingSessionViewModel(),
      );

      local.setActiveSource('panel');
      local.reportPosition('panel', _positionFor(_verse), display: _verse);
      await tester.pump(const Duration(milliseconds: 200));
      expect(localSettings.saveCalls, 0);

      local.dispose();
      expect(localSettings.currentReference, _verse);
      expect(localSettings.saveCalls, 1);

      await tester.pump(const Duration(milliseconds: 500));
      expect(localSettings.saveCalls, 1);
    });
  });

  group('pending scroll persist flush', () {
    testWidgets('navigateTo cancels and flushes immediately', (tester) async {
      viewModel.setActiveSource('panel');
      viewModel.reportPosition('panel', _positionFor(_verse), display: _verse);
      await tester.pump(const Duration(milliseconds: 200));
      expect(settings.saveCalls, 0);

      const target = Reference(bookId: 1, chapter: 3, verse: 1);
      viewModel.navigateTo(target);
      expect(settings.currentReference, target);
      expect(settings.saveCalls, 1);

      await tester.pump(const Duration(milliseconds: 500));
      expect(settings.currentReference, target);
      expect(settings.saveCalls, 1);
    });

    testWidgets('seekTo cancels and flushes immediately', (tester) async {
      viewModel.setActiveSource('panel');
      viewModel.reportPosition('panel', _positionFor(_verse), display: _verse);
      await tester.pump(const Duration(milliseconds: 200));
      expect(settings.saveCalls, 0);

      const target = Reference(bookId: 1, chapter: 2, verse: 7);
      viewModel.seekTo(target);
      expect(settings.currentReference, target);
      expect(settings.saveCalls, 1);

      await tester.pump(const Duration(milliseconds: 500));
      expect(settings.currentReference, target);
      expect(settings.saveCalls, 1);
    });

    testWidgets('seekTo an already-current reference still flushes', (
      tester,
    ) async {
      viewModel.setActiveSource('panel');
      viewModel.reportPosition('panel', _positionFor(_verse), display: _verse);
      await tester.pump(const Duration(milliseconds: 200));
      expect(settings.saveCalls, 0);

      viewModel.seekTo(_verse);
      expect(settings.currentReference, _verse);
      expect(settings.saveCalls, 1);

      await tester.pump(const Duration(milliseconds: 500));
      expect(settings.saveCalls, 1);
    });

    testWidgets('audio reference changes cancel and flush immediately', (
      tester,
    ) async {
      viewModel.setActiveSource('panel');
      viewModel.reportPosition('panel', _positionFor(_verse), display: _verse);
      await tester.pump(const Duration(milliseconds: 200));
      expect(settings.saveCalls, 0);

      viewModel.clearActiveSource();
      const target = Reference(bookId: 1, chapter: 2, verse: 8);
      viewModel.audioPlayerViewModel.reference.value = target;
      expect(settings.currentReference, target);
      expect(settings.saveCalls, 1);

      await tester.pump(const Duration(milliseconds: 500));
      expect(settings.currentReference, target);
      expect(settings.saveCalls, 1);
    });

    testWidgets('persistCurrentChapter cancels and flushes immediately', (
      tester,
    ) async {
      viewModel.setActiveSource('panel');
      viewModel.reportPosition('panel', _positionFor(_verse), display: _verse);
      await tester.pump(const Duration(milliseconds: 200));
      expect(settings.saveCalls, 0);

      await viewModel.persistCurrentChapter();
      expect(settings.currentReference, _verse);
      expect(settings.saveCalls, 1);

      await tester.pump(const Duration(milliseconds: 500));
      expect(settings.saveCalls, 1);
    });
  });

  group('flashWord', () {
    testWidgets('sets flashedWordId and clears it after 1.5 seconds', (
      tester,
    ) async {
      viewModel.flashWord('w1');

      expect(viewModel.flashedWordId.value, 'w1');

      await tester.pump(const Duration(milliseconds: 1000));
      expect(viewModel.flashedWordId.value, 'w1');

      await tester.pump(const Duration(milliseconds: 600));
      expect(viewModel.flashedWordId.value, isNull);
    });

    testWidgets('a second flash replaces the first and restarts the timer', (
      tester,
    ) async {
      viewModel.flashWord('w1');
      await tester.pump(const Duration(milliseconds: 1000));

      viewModel.flashWord('w2');
      expect(viewModel.flashedWordId.value, 'w2');

      await tester.pump(const Duration(milliseconds: 600));
      expect(viewModel.flashedWordId.value, 'w2');

      await tester.pump(const Duration(milliseconds: 900));
      expect(viewModel.flashedWordId.value, isNull);
    });

    testWidgets('dispose cancels a pending flash timer', (tester) async {
      final localViewModel = ReaderViewModel.ephemeral(
        initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
      );

      localViewModel.flashWord('w1');
      final flashedWordId = localViewModel.flashedWordId;
      localViewModel.dispose();

      await tester.pump(const Duration(seconds: 2));

      expect(flashedWordId.value, 'w1');
    });
  });

  group('flashVerse', () {
    testWidgets('sets the flashed reference and clears it after 1.5 seconds', (
      tester,
    ) async {
      const target = Reference(bookId: 8, chapter: 4, verse: 17);
      final seededPosition = viewModel.position;
      final seededDisplay = viewModel.displayReference;

      viewModel.flashVerse(target);

      expect(viewModel.flashedReference.value, target);
      expect(viewModel.position, seededPosition);
      expect(viewModel.displayReference, seededDisplay);
      expect(settings.saveCalls, 0);

      await tester.pump(const Duration(milliseconds: 1000));
      expect(viewModel.flashedReference.value, target);

      await tester.pump(const Duration(milliseconds: 500));
      expect(viewModel.flashedReference.value, isNull);
      expect(viewModel.position, seededPosition);
      expect(viewModel.displayReference, seededDisplay);
      expect(settings.saveCalls, 0);
    });

    testWidgets('a second flash replaces the first and restarts the timer', (
      tester,
    ) async {
      const first = Reference(bookId: 1, chapter: 2, verse: 4);
      const second = Reference(bookId: 8, chapter: 4, verse: 17);

      viewModel.flashVerse(first);
      await tester.pump(const Duration(milliseconds: 1000));

      viewModel.flashVerse(second);
      expect(viewModel.flashedReference.value, second);

      // The first timer would have fired at 1500ms; it was cancelled.
      await tester.pump(const Duration(milliseconds: 600));
      expect(viewModel.flashedReference.value, second);

      await tester.pump(const Duration(milliseconds: 900));
      expect(viewModel.flashedReference.value, isNull);
    });

    testWidgets('dispose cancels a pending flash timer', (tester) async {
      final localViewModel = ReaderViewModel.ephemeral(
        initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
      );
      const target = Reference(bookId: 8, chapter: 4, verse: 17);

      localViewModel.flashVerse(target);
      final flashedReference = localViewModel.flashedReference;
      localViewModel.dispose();

      await tester.pump(const Duration(seconds: 2));

      expect(flashedReference.value, target);
    });
  });

  test('persistCurrentChapter does not duplicate a saved reference', () async {
    viewModel.navigateTo(_verse);
    expect(settings.saveCalls, 1);

    await viewModel.persistCurrentChapter();

    expect(settings.currentReference, _verse);
    expect(settings.saveCalls, 1);
  });

  test('follows the shared parallel Bible setting and reanchors', () async {
    SharedPreferences.setMockInitialValues({});
    final sharedSettings = UserSettings();
    await sharedSettings.init();
    await getIt.unregister<UserSettings>();
    getIt.registerSingleton<UserSettings>(sharedSettings);
    final shared = ReaderSettingsViewModel();
    addTearDown(shared.dispose);
    final reader = ReaderViewModel.ephemeral(
      initialReference: _verse,
      readerSettings: shared,
    );
    addTearDown(reader.dispose);
    reader.navigateTo(const Reference(bookId: 1, chapter: 1, verse: 1));
    reader.setActiveSource('panel');
    reader.reportPosition(
      'panel',
      _positionFor(const Reference(bookId: 1, chapter: 2, verse: 4)),
      display: const Reference(bookId: 1, chapter: 2, verse: 4),
    );

    var notifications = 0;
    reader.addListener(() => notifications++);
    await shared.setHebrewFontScale(1.2);
    expect(notifications, 0);
    expect(
      reader.anchor.value,
      const Reference(bookId: 1, chapter: 1, verse: 1),
    );

    shared.setParallelBibleEnabled(true);

    expect(reader.isSinglePanel, isFalse);
    expect(notifications, 1);
    expect(
      reader.anchor.value,
      const Reference(bookId: 1, chapter: 2, verse: 1),
    );

    reader.togglePanelState();
    expect(shared.parallelBibleEnabled, isFalse);
    expect(reader.isSinglePanel, isTrue);

    shared.setParallelBibleEnabled(true);
    reader.closeBiblePanel();
    expect(shared.parallelBibleEnabled, isFalse);
    expect(reader.isSinglePanel, isTrue);
  });

  test('every reader follows the shared parallel Bible setting', () async {
    SharedPreferences.setMockInitialValues({});
    final sharedSettings = UserSettings();
    await sharedSettings.init();
    await getIt.unregister<UserSettings>();
    getIt.registerSingleton<UserSettings>(sharedSettings);
    final shared = ReaderSettingsViewModel();
    addTearDown(shared.dispose);
    final first = ReaderViewModel.ephemeral(
      initialReference: _verse,
      readerSettings: shared,
    );
    final second = ReaderViewModel.ephemeral(
      initialReference: _verse,
      readerSettings: shared,
    );
    addTearDown(first.dispose);
    addTearDown(second.dispose);

    first.togglePanelState();

    expect(shared.parallelBibleEnabled, isTrue);
    expect(first.isSinglePanel, isFalse);
    expect(second.isSinglePanel, isFalse);

    second.closeBiblePanel();

    expect(shared.parallelBibleEnabled, isFalse);
    expect(first.isSinglePanel, isTrue);
    expect(second.isSinglePanel, isTrue);
  });

  test('panel toggles reanchor and flip the panel state', () {
    viewModel.navigateTo(const Reference(bookId: 1, chapter: 1, verse: 1));
    viewModel.setActiveSource('panel');
    viewModel.reportPosition(
      'panel',
      _positionFor(const Reference(bookId: 1, chapter: 2, verse: 4)),
      display: const Reference(bookId: 1, chapter: 2, verse: 4),
    );

    viewModel.togglePanelState();

    expect(viewModel.isSinglePanel, isFalse);
    expect(
      viewModel.anchor.value,
      const Reference(bookId: 1, chapter: 2, verse: 1),
    );

    viewModel.closeBiblePanel();
    expect(viewModel.isSinglePanel, isTrue);
  });

  test(
    'reanchorToCurrentReference moves the anchor to the display chapter',
    () {
      viewModel.navigateTo(const Reference(bookId: 1, chapter: 1, verse: 1));
      viewModel.setActiveSource('panel');
      viewModel.reportPosition(
        'panel',
        _positionFor(const Reference(bookId: 1, chapter: 2, verse: 4)),
        display: const Reference(bookId: 1, chapter: 2, verse: 4),
      );

      viewModel.reanchorToCurrentReference();

      expect(
        viewModel.anchor.value,
        const Reference(bookId: 1, chapter: 2, verse: 1),
      );
      expect(viewModel.isSourceActive('panel'), isTrue);
    },
  );

  test(
    'audio reference changes seek with animation unless a panel is active',
    () {
      final audio = viewModel.audioPlayerViewModel.reference;

      audio.value = _verse;
      expect(viewModel.displayReference, _verse);
      expect(viewModel.lastUpdateIsSeek, isTrue);
      expect(viewModel.lastUpdateAnimated, isTrue);

      viewModel.setActiveSource('panel');
      audio.value = const Reference(bookId: 1, chapter: 3, verse: 1);
      expect(viewModel.displayReference, _verse);
    },
  );

  group('chapter view models', () {
    test('create-or-get returns the same view model for the same key', () {
      final first = viewModel.chapterViewModel(1, 2);
      final second = viewModel.chapterViewModel(1, 2);

      expect(second, same(first));
      expect(viewModel.chapterViewModel(1, 3), isNot(same(first)));
    });

    test('evicts and disposes chapters outside the anchor +/- 1', () {
      final chapter1 = viewModel.chapterViewModel(1, 1);
      final chapter2 = viewModel.chapterViewModel(1, 2);
      final chapter3 = viewModel.chapterViewModel(1, 3);
      final chapter4 = viewModel.chapterViewModel(1, 4);
      final otherBook = viewModel.chapterViewModel(2, 1);

      viewModel.navigateTo(const Reference(bookId: 1, chapter: 3, verse: 1));

      expect(viewModel.chapterViewModel(1, 2), same(chapter2));
      expect(viewModel.chapterViewModel(1, 3), same(chapter3));
      expect(viewModel.chapterViewModel(1, 4), same(chapter4));
      expect(viewModel.chapterViewModel(1, 1), isNot(same(chapter1)));
      expect(viewModel.chapterViewModel(2, 1), isNot(same(otherBook)));
      expect(
        () => chapter1.hebrewGreekWords.addListener(() {}),
        throwsFlutterError,
      );
    });

    test('dispose disposes all cached chapter view models', () {
      final reader = ReaderViewModel.ephemeral(initialReference: _verse);
      final chapter = reader.chapterViewModel(1, 2);

      reader.dispose();

      expect(
        () => chapter.hebrewGreekWords.addListener(() {}),
        throwsFlutterError,
      );
    });
  });
}
