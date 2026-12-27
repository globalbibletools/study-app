import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/bible_window_view_model.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/domains/resources/resource_language.dart';
import 'package:gbt/reader/ui/bible_panel/bible_window_chapter.dart';
import 'package:gbt/reader/ui/scroll/verse_sync_layout.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart';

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

  Future<ChapterGeometry> pumpAndReadGeometry(
    WidgetTester tester,
    VerseLayout layout,
  ) async {
    ChapterGeometry? publishedGeometry;
    final state = LoadedChapter<BibleChapterContent>(
      key: const ChapterWindowKey(
        sourceId: 'test_bible',
        bookId: 1,
        chapter: 1,
      ),
      content: BibleChapterContent(
        lines: _lines(),
        textDirection: ResourceLanguageTextDirection.ltr,
      ),
    );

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
            child: BibleWindowChapter(
              bookId: 1,
              chapter: 1,
              verseLayout: layout,
              state: state,
              fontSize: 20,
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
}
