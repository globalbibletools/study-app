import 'package:cupertino_ui/cupertino_ui.dart';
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
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/ui/reader_view.dart';
import 'package:gbt/services/app_guide/app_guide_manager.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/services/download/download.dart';
import 'package:gbt/services/gloss/gloss_database.dart';
import 'package:gbt/services/gloss/gloss_service.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/common/verse_list_item.dart';
import 'package:gbt/ui/home/home_manager.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:scripture/scripture.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../fixtures/bible_navigation_fixture.dart';
import '../../../../fixtures/fake_audio_service.dart';
import '../../../../fixtures/fake_messenger_view_model.dart';

import 'package:gbt/ui/home/word_details_dialog/similar_verses/similar_verses_page.dart';

class FakeHebrewGreekDatabase implements HebrewGreekDatabase {
  List<Reference> references = [
    const Reference(bookId: 8, chapter: 4, verse: 17),
  ];

  @override
  Future<String?> strongsCodeRoot(String strongsCode) async => 'דּוֹד';

  @override
  Future<List<Reference>> allVersesForStrongsCode(String strongsCode) async =>
      references;

  @override
  Future<List<Reference>> searchExactMatchNoPunctuation(String word) async =>
      references;

  @override
  Future<List<HebrewGreekWord>> getChapter(int bookId, int chapter) async => [
    for (final reference in references)
      HebrewGreekWord(
        id: 'w-${reference.chapter}-${reference.verse}',
        reference: reference,
        text: 'דָּוִד',
        strongsCode: 'H1732',
      ),
  ];

  @override
  Future<List<HebrewGreekWord>> wordsForVerse(
    Reference reference, {
    bool includeStrongs = false,
  }) async => [
    HebrewGreekWord(
      id: 'w1',
      reference: reference,
      text: 'דָּוִד',
      strongsCode: 'H1732',
    ),
  ];

  @override
  Future<HebrewGreekWord?> getWordForId(String wordId) async => HebrewGreekWord(
    id: wordId,
    reference: const Reference(bookId: 8, chapter: 4, verse: 17),
    text: 'דָּוִד',
    strongsCode: 'H1732',
  );

  @override
  Future<(String, String)?> getStrongsAndGrammar(String wordId) async =>
      ('H1732', 'Np-ms');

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
    void Function(String bibleId)? onDatabaseMissing,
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

class FakeGlossService implements GlossService {
  @override
  Future<GlossResult?> glossForId({
    required String wordId,
    void Function(String)? onDatabaseMissing,
  }) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HomeManager homeManager;
  late FakeHebrewGreekDatabase hebrewGreekDatabase;

  const testWord = 'דָּוִד';
  const testStrongsCode = 'H1732';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();

    final settings = UserSettings();
    await settings.init();
    hebrewGreekDatabase = FakeHebrewGreekDatabase();
    getIt.registerSingleton<UserSettings>(settings);
    getIt.registerSingleton<DownloadService>(FakeDownloadService());
    getIt.registerSingleton<ResourceService>(FakeResourceService());
    getIt.registerSingleton<AudioService>(FakeAudioService());
    getIt.registerSingleton<HebrewGreekDatabase>(hebrewGreekDatabase);
    getIt.registerSingleton<GlossService>(FakeGlossService());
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

    homeManager = HomeManager();
    getIt.registerSingleton<HomeManager>(homeManager);
  });

  tearDown(() {
    homeManager.dispose();
  });

  Widget wrap(Widget home) {
    return MaterialApp(
      theme: lightTheme,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en')],
      home: Material(child: home),
    );
  }

  testWidgets('renders root title and table rows icon button', (tester) async {
    await tester.pumpWidget(
      wrap(SimilarVersesPage(word: testWord, strongsCode: testStrongsCode)),
    );

    await tester.pumpAndSettle();

    expect(find.text('דּוֹד'), findsOneWidget);
    expect(find.byIcon(Icons.table_rows_outlined), findsOneWidget);
    expect(find.byType(VerseListItem), findsOneWidget);
  });

  testWidgets('tapping reference pushes preview on the root navigator', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        Navigator(
          onGenerateRoute: (settings) => MaterialPageRoute(
            builder: (_) =>
                SimilarVersesPage(word: testWord, strongsCode: testStrongsCode),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final rootNavigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    final nestedNavigator = tester.state<NavigatorState>(
      find.byType(Navigator).last,
    );
    expect(rootNavigator.canPop(), isFalse);
    expect(nestedNavigator.canPop(), isFalse);

    await tester.tap(find.text('Ruth 4:17'));
    await tester.pumpAndSettle();

    expect(find.byType(ReaderView), findsOneWidget);
    expect(rootNavigator.canPop(), isTrue);
    expect(nestedNavigator.canPop(), isFalse);
    expect(
      homeManager.reader.currentReference,
      const Reference(bookId: 1, chapter: 1, verse: 1),
    );

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.byType(ReaderView), findsNothing);
    expect(find.byType(SimilarVersesPage), findsOneWidget);
  });

  testWidgets('back from preview preserves list scroll state', (tester) async {
    hebrewGreekDatabase.references = [
      for (var verse = 1; verse <= 30; verse++)
        Reference(bookId: 8, chapter: 4, verse: verse),
    ];
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Material(
                      child: SimilarVersesPage(
                        word: testWord,
                        strongsCode: testStrongsCode,
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Open Similar'),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Similar'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();

    final beforeOffset = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position
        .pixels;
    expect(beforeOffset, greaterThan(0));

    await tester.tap(find.byIcon(Icons.arrow_outward).hitTestable().first);
    await tester.pumpAndSettle();

    expect(find.byType(ReaderView), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.byType(SimilarVersesPage), findsOneWidget);
    final afterOffset = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position
        .pixels;
    expect(afterOffset, beforeOffset);
  });
}
