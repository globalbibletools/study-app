import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/audio/audio_service.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/reader_body.dart';
import 'package:gbt/data/bible_repository.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fixtures/bible_navigation_fixture.dart';
import '../../fixtures/fake_audio_service.dart';
import '../../fixtures/fake_bible_repository.dart';
import '../../fixtures/fake_messenger_view_model.dart';
import '../../fixtures/fake_resource_repository.dart';
import '../../fixtures/fake_resource_service.dart';

class _FakeHebrewGreekDatabase implements HebrewGreekDatabase {
  final requested = <(int, int)>[];

  @override
  Future<List<HebrewGreekWord>> getChapter(int bookId, int chapter) async {
    requested.add((bookId, chapter));
    return [
      for (var verse = 1; verse <= 3; verse++)
        HebrewGreekWord(
          id: '$bookId-$chapter-$verse',
          reference: Reference(bookId: bookId, chapter: chapter, verse: verse),
          text: 'word-$chapter-$verse',
        ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailingBibleRepository extends FakeBibleRepository {
  _FailingBibleRepository({super.linesByChapter});

  bool fail = false;

  @override
  Future<List<UsfmLine>> getChapter(
    String bibleId,
    int bookId,
    int chapter,
  ) async {
    if (fail) throw StateError('chapter load failed');
    return super.getChapter(bibleId, bookId, chapter);
  }
}

Widget _wrap(Widget child) => MaterialApp(
  theme: lightTheme,
  locale: const Locale('en'),
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeHebrewGreekDatabase hebrewGreekDb;
  late _FailingBibleRepository bibleRepository;
  late FakeResourceService resourceService;
  late ReaderSettingsViewModel settings;
  late ReaderViewModel reader;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();

    final userSettings = SettingsRepository();
    await userSettings.init();
    hebrewGreekDb = _FakeHebrewGreekDatabase();
    bibleRepository = _FailingBibleRepository(
      linesByChapter: {
        for (var chapter = 1; chapter <= 5; chapter++)
          (1, chapter): [
            UsfmLine(
              bookChapterVerse: 1001001,
              text: 'translation-$chapter-1',
              format: ParagraphFormat.p,
            ),
          ],
      },
    );
    resourceService = FakeResourceService();

    getIt.registerSingleton<SettingsRepository>(userSettings);
    getIt.registerSingleton<ResourceRepository>(FakeResourceRepository());
    getIt.registerSingleton<BibleNavigation>(createTestBibleNavigation());
    getIt.registerSingleton<AudioService>(FakeAudioService());
    getIt.registerSingleton<HebrewGreekDatabase>(hebrewGreekDb);
    getIt.registerSingleton<BibleRepository>(bibleRepository);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<MessengerViewModel>(FakeMessengerViewModel());
    settings = ReaderSettingsViewModel();
    getIt.registerSingleton<ReaderSettingsViewModel>(settings);
    settings.setParallelBibleEnabled(true);
    reader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
    );
  });

  tearDown(() async {
    reader.dispose();
    await getIt.reset();
  });

  testWidgets('both panels render from their chapter windows', (tester) async {
    await tester.pumpWidget(
      _wrap(ReaderBody(reader: reader, settings: settings)),
    );
    await tester.pumpAndSettle();

    final hebrewGreekInitial = [
      for (final chapter in reader.hebrewGreekWindow.chapters)
        chapter.key.chapter,
    ];
    final bibleInitial = [
      for (final chapter in reader.bibleWindow.chapters) chapter.key.chapter,
    ];
    expect(
      hebrewGreekInitial,
      orderedEquals([for (var i = 1; i <= hebrewGreekInitial.length; i++) i]),
    );
    expect(hebrewGreekInitial, containsAll([1, 2, 3]));
    expect(
      bibleInitial,
      orderedEquals([for (var i = 1; i <= bibleInitial.length; i++) i]),
    );
    expect(bibleInitial, containsAll([1, 2, 3]));
    expect(hebrewGreekDb.requested, containsAll([(1, 1), (1, 2), (1, 3)]));
    expect(
      bibleRepository.loadCounts.keys,
      containsAll([(1, 1), (1, 2), (1, 3)]),
    );

    expect(find.text('Genesis 1'), findsNWidgets(2));
    expect(find.text('Genesis 2'), findsNWidgets(2));

    reader.navigateTo(const Reference(bookId: 1, chapter: 2, verse: 1));
    await tester.pumpAndSettle();

    expect(
      reader.hebrewGreekWindow.chapters.map((c) => c.key.chapter),
      containsAll([1, 2, 3, 4]),
    );
    expect(
      reader.bibleWindow.chapters.map((c) => c.key.chapter),
      containsAll([1, 2, 3, 4]),
    );
    expect(hebrewGreekDb.requested, contains((1, 4)));
    expect(bibleRepository.loadCounts[(1, 4)], greaterThan(0));
    expect(find.text('Genesis 4'), findsNWidgets(2));
  });

  testWidgets('an empty failed window shows a retryable error', (tester) async {
    bibleRepository.fail = true;
    await tester.pumpWidget(
      _wrap(ReaderBody(reader: reader, settings: settings)),
    );
    await tester.pumpAndSettle();

    expect(reader.bibleWindow.chapters, isEmpty);
    expect(reader.bibleWindow.seedState.hasError, isTrue);
    expect(find.text('Error loading content.'), findsOneWidget);

    bibleRepository.fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(reader.bibleWindow.seedState.isIdle, isTrue);
    expect(reader.bibleWindow.chapters, isNotEmpty);
    expect(find.text('Error loading content.'), findsNothing);
  });
}
