import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/bible_core/audio_query_service.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/design/elements/Spinner.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/domains/bible_core/bible_query_service.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/reader/ui/bible_panel/bible_chapter.dart';
import 'package:gbt/reader/ui/scroll/verse_sync_layout.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fixtures/fake_audio_query_service.dart';
import '../../../fixtures/fake_bible_query_service.dart';
import '../../../fixtures/fake_resource_service.dart';
import '../../../fixtures/fake_resource_query_service.dart';

List<UsfmLine> _lines() => [
  UsfmLine(
    bookChapterVerse: 1001001,
    text: 'In the beginning God created the heavens and the earth.',
    format: ParagraphFormat.p,
  ),
  UsfmLine(
    bookChapterVerse: 1001002,
    text: 'And the earth was without form and void.',
    format: ParagraphFormat.p,
  ),
  UsfmLine(
    bookChapterVerse: 1001003,
    text: 'And God said, Let there be light.',
    format: ParagraphFormat.p,
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    getIt.registerSingleton<ResourceQueryService>(FakeResourceQueryService());
    getIt.registerLazySingleton<ReaderSettingsViewModel>(
      () => ReaderSettingsViewModel(),
    );

    final settings = SettingsRepository();
    await settings.init();
    await settings.currentBible.set('test_bible');
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<BibleQueryService>(
      FakeBibleQueryService(linesByChapter: {(1, 1): _lines()}),
    );
    getIt.registerSingleton<ResourceService>(FakeResourceService());
    getIt.registerSingleton<BibleNavigation>(
      BibleNavigation.withCounts({(1, 1): 31}),
    );
    getIt.registerSingleton<AudioQueryService>(FakeAudioQueryService());
  });

  tearDown(() async {
    await getIt.reset();
  });

  Future<ChapterGeometry> pumpAndReadGeometry(
    WidgetTester tester,
    VerseLayout layout,
  ) async {
    ChapterGeometry? publishedGeometry;
    final reader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
    );
    addTearDown(reader.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NotificationListener<ChapterGeometryChangedNotification>(
            onNotification: (notification) {
              publishedGeometry = notification.geometry;
              return false;
            },
            child: BibleChapter(
              bookId: 1,
              chapter: 1,
              verseLayout: layout,
              reader: reader,
              readerChapterViewModel: reader.chapterViewModel(1, 1),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      publishedGeometry,
      isNotNull,
      reason: 'chapter should publish its geometry via notification',
    );
    return publishedGeometry!;
  }

  void expectValidGeometry(ChapterGeometry geometry) {
    expect(geometry.spans.keys, containsAll([1, 2, 3]));

    final spans = geometry.spans.values.toList()
      ..sort((a, b) => a.start.compareTo(b.start));

    expect(spans.first.start, 0, reason: 'first verse owns chapter top');
    for (var i = 0; i < spans.length; i++) {
      expect(spans[i].end, greaterThanOrEqualTo(spans[i].start));
      if (i > 0) {
        expect(
          spans[i].start,
          spans[i - 1].end,
          reason: 'verse spans must be contiguous',
        );
      }
    }

    expect(geometry.spans[1]!.end, greaterThan(geometry.spans[1]!.start));
  }

  testWidgets('paragraph layout measures verse numbers from RenderPassage', (
    tester,
  ) async {
    final geometry = await pumpAndReadGeometry(tester, VerseLayout.paragraph);
    expectValidGeometry(geometry);
  });

  testWidgets(
    'verse-per-line layout measures verse numbers from RenderPassage',
    (tester) async {
      final geometry = await pumpAndReadGeometry(
        tester,
        VerseLayout.versePerLine,
      );
      expectValidGeometry(geometry);
    },
  );

  testWidgets('remounting the same chapter reuses cached translation', (
    tester,
  ) async {
    final queryService = getIt<BibleQueryService>() as FakeBibleQueryService;
    final reader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
    );
    addTearDown(reader.dispose);
    final chapter = reader.chapterViewModel(1, 1);

    Widget chapterWidget() {
      return MaterialApp(
        theme: lightTheme,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: BibleChapter(
            bookId: 1,
            chapter: 1,
            verseLayout: VerseLayout.paragraph,
            reader: reader,
            readerChapterViewModel: chapter,
          ),
        ),
      );
    }

    await tester.pumpWidget(chapterWidget());
    await tester.pumpAndSettle();
    expect(queryService.loadCounts[(1, 1)], 1);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    await tester.pumpWidget(chapterWidget());
    await tester.pumpAndSettle();
    expect(queryService.loadCounts[(1, 1)], 1);
    expect(find.byType(Spinner), findsNothing);
  });
}
