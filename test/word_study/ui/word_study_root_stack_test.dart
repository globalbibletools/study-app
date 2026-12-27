import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart' show BoxHitTestResult;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/app_state.dart';
import 'package:gbt/audio/audio_service.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/data/bible_repository.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/reader/hebrew_greek_window_view_model.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/hebrew_greek_panel/chapter.dart';
import 'package:gbt/reader/ui/hebrew_greek_panel/text.dart';
import 'package:gbt/reader/ui/reader_body.dart';
import 'package:gbt/reader/ui/reader_view.dart';
import 'package:gbt/services/app_guide/app_guide_manager.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/resources/download_service.dart';
import 'package:gbt/services/gloss/gloss_database.dart';
import 'package:gbt/services/gloss/gloss_service.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/word_study/data_access/lexicon_database.dart';
import 'package:gbt/reading_plan/ui/reading_session_hud.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/word_study/ui/similar_verses_page.dart';
import 'package:gbt/word_study/ui/word_study_bottom_sheet.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:scripture/scripture.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fixtures/bible_navigation_fixture.dart';
import '../../fixtures/fake_audio_service.dart';
import '../../fixtures/fake_messenger_view_model.dart';

class FakeHebrewGreekDatabase implements HebrewGreekDatabase {
  @override
  Future<String?> strongsCodeRoot(String strongsCode) async =>
      strongsCode.startsWith('G') ? 'λεγω' : 'דּוֹד';

  final List<Reference> _allReferences = const [
    Reference(bookId: 8, chapter: 4, verse: 17),
    Reference(bookId: 43, chapter: 3, verse: 16),
  ];

  @override
  Future<List<Reference>> allVersesForStrongsCode(String strongsCode) async =>
      _allReferences;

  @override
  Future<int> countVersesForStrongsCode(String strongsCode) async =>
      _allReferences.length;

  @override
  Future<List<Reference>> versesForStrongsCodePage(
    String strongsCode, {
    required int offset,
    required int limit,
  }) async {
    if (offset >= _allReferences.length) return const [];
    final end = offset + limit < _allReferences.length
        ? offset + limit
        : _allReferences.length;
    return _allReferences.sublist(offset, end);
  }

  @override
  Future<List<Reference>> searchExactMatchNoPunctuation(String word) async => [
    const Reference(bookId: 8, chapter: 4, verse: 17),
  ];

  @override
  Future<int> countSearchExactMatchNoPunctuation(String word) async => 1;

  @override
  Future<List<Reference>> searchExactMatchNoPunctuationPage(
    String word, {
    required int offset,
    required int limit,
  }) async => [
    if (offset == 0) const Reference(bookId: 8, chapter: 4, verse: 17),
  ];

  @override
  Future<List<HebrewGreekWord>> getChapter(int bookId, int chapter) async {
    if (bookId == 8 && chapter == 4) {
      return [_ruthWord(const Reference(bookId: 8, chapter: 4, verse: 17))];
    }
    if (bookId == 43 && chapter == 3) {
      return [_johnWord(const Reference(bookId: 43, chapter: 3, verse: 16))];
    }
    return const [];
  }

  @override
  Future<List<HebrewGreekWord>> wordsForVerse(
    Reference reference, {
    bool includeStrongs = false,
  }) async => [
    if (reference.bookId == 43) _johnWord(reference) else _ruthWord(reference),
  ];

  @override
  Future<HebrewGreekWord?> getWordForId(String wordId) async {
    if (wordId == 'w-john') {
      return _johnWord(const Reference(bookId: 43, chapter: 3, verse: 16));
    }
    if (wordId == 'w-ruth') {
      return _ruthWord(const Reference(bookId: 8, chapter: 4, verse: 17));
    }
    return null;
  }

  @override
  Future<(String, String)?> getStrongsAndGrammar(String wordId) async =>
      wordId == 'w-john' ? ('G3056', 'N-ms') : ('H1732', 'Np-ms');

  HebrewGreekWord _ruthWord(Reference reference) => HebrewGreekWord(
    id: 'w-ruth',
    reference: reference,
    text: 'דָּוִד',
    strongsCode: 'H1732',
  );

  HebrewGreekWord _johnWord(Reference reference) => HebrewGreekWord(
    id: 'w-john',
    reference: reference,
    text: 'λόγος',
    strongsCode: 'G3056',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeGlossService implements GlossService {
  @override
  Future<GlossResult?> glossForId({
    required String wordId,
    bool acquire = true,
  }) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeLexiconsDatabase implements LexiconsDatabase {
  @override
  Future<List<LexiconMeaning>> getMeaningsForStrongs(String strongs) async =>
      [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeResourceService implements ResourceService {
  @override
  Future<bool> resourceExists(ResourceType type, String id) async => false;

  @override
  Future<String> getResourceLocalPath(ResourceType type, String id) async =>
      '/mock/$id.db';

  @override
  Future<ResourceHandle> getResourceHandle(
    ResourceType type,
    String id, {
    required ResourceHandleCallback onChange,
  }) async {
    return ResourceHandle(
      path: await getResourceLocalPath(type, id),
      close: () {},
    );
  }

  @override
  Future<List<Resource>> getResourcesByType(
    ResourceType resourceType, {
    bool includeRemoved = true,
    String? langCode,
  }) async => [];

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
  }) async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeReadingSessionViewModel implements ReadingSessionViewModel {
  void Function(Reference)? navigationTarget;
  @override
  void attachNavigationTarget(void Function(Reference)? navigateTo) {
    navigationTarget = navigateTo;
  }

  @override
  void dispose() {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAppGuideManager implements AppGuideManager {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrap(Widget home) {
  return MaterialApp(
    theme: lightTheme,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en')],
    home: home,
  );
}

Offset _findWordCenter(WidgetTester tester, String wordId) {
  final render = tester.renderObject<RenderHebrewGreekText>(
    find.byType(HebrewGreekText),
  );
  for (double y = 1; y < render.size.height; y += 4) {
    for (double x = 1; x < render.size.width; x += 4) {
      final result = BoxHitTestResult();
      if (!render.hitTest(result, position: Offset(x, y))) continue;
      final entry = result.path.last;
      if (entry is HebrewGreekWordHitTestEntry && entry.wordId == wordId) {
        return render.localToGlobal(entry.wordRenderer.rect!.center);
      }
    }
  }
  throw TestFailure('Could not find a hit test point for word $wordId');
}

Future<ReaderViewModel> _rootReader(Reference reference) async {
  final settings = getIt<SettingsRepository>();
  await settings.currentReference.set(reference);
  return ReaderViewModel.root(
    settings: settings,
    session: getIt<ReadingSessionViewModel>(),
  );
}

Future<void> _pumpChapter(
  WidgetTester tester, {
  required ReaderViewModel reader,
}) async {
  final words = await getIt<HebrewGreekDatabase>().getChapter(8, 4);
  await tester.pumpWidget(
    _wrap(
      Scaffold(
        body: HebrewGreekChapter(
          bookId: 8,
          chapter: 4,
          fontSize: 20,
          verseLayout: VerseLayout.paragraph,
          reader: reader,
          windowEntry: LoadedChapter(
            key: const ChapterWindowKey(
              sourceId: HebrewGreekWindowViewModel.hebrewGreekSourceId,
              bookId: 8,
              chapter: 4,
            ),
            content: words,
          ),
          chapterViewModel: null,
          audioHighlightNotifier: reader.audioPlayerViewModel.reference,
          flashHighlightNotifier: reader.flashedReference,
          flashedWordId: reader.flashedWordId,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();

    final settings = SettingsRepository();
    await settings.init();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<DownloadService>(FakeDownloadService());
    getIt.registerSingleton<ResourceService>(FakeResourceService());
    getIt.registerSingleton<BibleRepository>(BibleRepository());
    getIt.registerSingleton<AudioService>(FakeAudioService());
    getIt.registerSingleton<HebrewGreekDatabase>(FakeHebrewGreekDatabase());
    getIt.registerSingleton<GlossService>(FakeGlossService());
    getIt.registerSingleton<LexiconsDatabase>(FakeLexiconsDatabase());
    getIt.registerSingleton<BibleService>(FakeBibleService());
    getIt.registerSingleton<ReadingSessionViewModel>(
      FakeReadingSessionViewModel(),
    );
    getIt.registerSingleton<AppGuideManager>(FakeAppGuideManager());
    getIt.registerSingleton<BibleNavigation>(createTestBibleNavigation());
    getIt.registerSingleton<AppState>(AppState());
    getIt.registerSingleton<MessengerViewModel>(FakeMessengerViewModel());
    getIt.registerLazySingleton<ReaderSettingsViewModel>(
      () => ReaderSettingsViewModel(),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('word study sheets and previews stack on the root navigator '
      'and flash on their own reader', (tester) async {
    const originalReference = Reference(bookId: 8, chapter: 4, verse: 17);
    final rootReader = await _rootReader(originalReference);
    addTearDown(rootReader.dispose);
    final originalPosition = rootReader.position;

    await _pumpChapter(tester, reader: rootReader);

    await tester.longPressAt(_findWordCenter(tester, 'w-ruth'));
    await tester.pumpAndSettle();
    expect(find.byType(WordStudyBottomSheet), findsOneWidget);
    expect(find.byType(ModalBottomSheet), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('wordStudyTitle')))
          .textSpan
          ?.toPlainText(),
      'Word Study: דָּוִד',
    );

    expect(find.byIcon(Icons.copy), findsOneWidget);
    expect(find.byIcon(Icons.list), findsOneWidget);

    await tester.tap(find.byIcon(Icons.list));
    await tester.pumpAndSettle();
    expect(find.byType(SimilarVersesPage), findsOneWidget);

    await tester.tap(find.text('John 3:16'));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderView), findsOneWidget);
    final previewReader = tester
        .widget<ReaderBody>(find.byType(ReaderBody))
        .reader;

    await tester.longPressAt(_findWordCenter(tester, 'w-john'));
    await tester.pumpAndSettle();
    expect(
      find.byType(WordStudyBottomSheet, skipOffstage: false),
      findsNWidgets(2),
    );
    final previewTitle = tester.widget<Text>(
      find.descendant(
        of: find.byType(WordStudyBottomSheet).last,
        matching: find.byKey(const ValueKey('wordStudyTitle')),
      ),
    );
    expect(previewTitle.textSpan?.toPlainText(), 'Word Study: λόγος');
    final previewSheet = find.byType(WordStudyBottomSheet).last;
    expect(
      find.descendant(of: previewSheet, matching: find.byIcon(Icons.copy)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: previewSheet, matching: find.byIcon(Icons.list)),
      findsNothing,
    );

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(previewReader.flashedWordId.value, 'w-john');
    expect(find.byType(ReaderView), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderView), findsNothing);
    expect(find.byType(SimilarVersesPage), findsOneWidget);

    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(SimilarVersesPage), findsNothing);
    expect(find.byType(WordStudyBottomSheet), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('wordStudyTitle')))
          .textSpan
          ?.toPlainText(),
      'Word Study: דָּוִד',
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(WordStudyBottomSheet), findsNothing);
    expect(find.byType(ModalBottomSheet), findsNothing);
    expect(rootReader.flashedWordId.value, 'w-ruth');
    expect(rootReader.currentReference, originalReference);
    expect(rootReader.position, originalPosition);

    await tester.pump(const Duration(milliseconds: 1600));
    expect(rootReader.flashedWordId.value, isNull);
  });

  testWidgets(
    'barrier dismiss closes only the word study sheet and flashes the word',
    (tester) async {
      const originalReference = Reference(bookId: 8, chapter: 4, verse: 17);
      final rootReader = await _rootReader(originalReference);
      addTearDown(rootReader.dispose);

      await _pumpChapter(tester, reader: rootReader);

      await tester.longPressAt(_findWordCenter(tester, 'w-ruth'));
      await tester.pumpAndSettle();
      expect(find.byType(WordStudyBottomSheet), findsOneWidget);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(find.byType(WordStudyBottomSheet), findsNothing);
      expect(rootReader.flashedWordId.value, 'w-ruth');
      expect(rootReader.currentReference, originalReference);
      expect(find.byType(HebrewGreekChapter), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1600));
      expect(rootReader.flashedWordId.value, isNull);
    },
  );

  testWidgets('preview reader does not create a session or persist', (
    tester,
  ) async {
    const originalReference = Reference(bookId: 8, chapter: 4, verse: 17);
    final rootReader = await _rootReader(originalReference);
    addTearDown(rootReader.dispose);

    await _pumpChapter(tester, reader: rootReader);
    await tester.longPressAt(_findWordCenter(tester, 'w-ruth'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.list));
    await tester.pumpAndSettle();
    await tester.tap(find.text('John 3:16'));
    await tester.pumpAndSettle();

    final previewBody = tester.widget<ReaderBody>(find.byType(ReaderBody));
    expect(previewBody.reader.session, isNull);
    expect(
      previewBody.reader.currentReference,
      const Reference(bookId: 43, chapter: 3, verse: 16),
    );
    expect(find.byType(ReadingSessionHud), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderView), findsNothing);
  });
}
