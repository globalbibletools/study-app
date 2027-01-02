import 'package:flutter/gestures.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/word.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/domains/bible_core/gloss_query_service.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/features/gloss_preview/gloss_popover.dart';
import 'package:gbt/features/search/components/verse_results_list.dart';
import 'package:gbt/features/search/verse_result.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fixtures/fake_gloss_query_service.dart';
import '../../../fixtures/fake_resource_query_service.dart';
import '../../../fixtures/fake_resource_service.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: lightTheme,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en')],
    home: Scaffold(body: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const reference = Reference(bookId: 1, chapter: 1, verse: 1);
  final words = [
    HebrewGreekWord(
      id: 'w1',
      reference: reference,
      text: 'בְּרֵאשִׁ֖ית',
      strongsCode: 'H7225',
    ),
    HebrewGreekWord(
      id: 'w2',
      reference: reference,
      text: 'בָּרָ֣א',
      strongsCode: 'H1254',
    ),
  ];

  late FakeGlossQueryService glossQueryService;
  late FakeResourceService resourceService;
  late FakeResourceQueryService resourceQueryService;
  late SettingsRepository settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    settings = SettingsRepository();
    await settings.init();
    getIt.registerSingleton<SettingsRepository>(settings);
    glossQueryService = FakeGlossQueryService(
      glosses: {
        'w1': const Gloss(text: 'in the beginning', isAiGenerated: false),
      },
    );
    resourceService = FakeResourceService();
    resourceQueryService = FakeResourceQueryService(
      textDirection: ResourceLanguageTextDirection.rtl,
    );
    getIt.registerSingleton<GlossQueryService>(glossQueryService);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<ResourceQueryService>(resourceQueryService);
  });

  tearDown(GlossPopover.dismissActive);

  testWidgets('renders formatted reference and loaded words', (tester) async {
    await tester.pumpWidget(
      _wrap(
        VerseListItem(
          result: VerseResult(
            reference: reference,
            words: words,
            highlightedWordIds: const {'w1'},
          ),
          textDirection: TextDirection.rtl,
        ),
      ),
    );

    expect(find.text('Genesis 1:1'), findsOneWidget);
    final verseText = find.byWidgetPredicate(
      (widget) =>
          widget is RichText &&
          widget.text.toPlainText().contains('בְּרֵאשִׁ֖ית'),
    );
    expect(verseText, findsOneWidget);
    expect(tester.widget<RichText>(verseText).text.style?.fontFamily, 'sbl');
  });

  testWidgets('renders parallel translation rows with badges', (tester) async {
    await tester.pumpWidget(
      _wrap(
        VerseListItem(
          result: VerseResult(
            reference: reference,
            words: words,
            highlightedWordIds: const {},
            parallelVerses: const [
              ParallelVerseData(
                bibleId: 'eng_ult',
                badge: 'ULT',
                text: 'In the beginning God created.',
              ),
              ParallelVerseData(
                bibleId: 'eng_bsb',
                badge: 'BSB',
                text: 'In the beginning God created.',
              ),
            ],
          ),
          textDirection: TextDirection.rtl,
        ),
      ),
    );

    expect(find.text('ULT'), findsOneWidget);
    expect(find.text('BSB'), findsOneWidget);
    final parallelText = find.text('In the beginning God created.');
    expect(parallelText, findsNWidgets(2));
    expect(
      tester.widget<Text>(parallelText.first).style?.fontFamily,
      'Noto Serif',
    );
  });

  testWidgets(
    'tapping a word shows its gloss popup with the language direction',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          VerseListItem(
            result: VerseResult(
              reference: reference,
              words: words,
              highlightedWordIds: const {},
            ),
            textDirection: TextDirection.rtl,
          ),
        ),
      );

      final richTextFinder = find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText().contains('בְּרֵאשִׁ֖ית'),
      );
      final richText = tester.firstWidget<RichText>(richTextFinder);
      final rootSpan = richText.text as TextSpan;
      final verseSpan = rootSpan.children!.first as TextSpan;
      final firstSpan = verseSpan.children!.first as TextSpan;
      final recognizer = firstSpan.recognizer as TapGestureRecognizer;

      recognizer.onTapUp?.call(
        TapUpDetails(
          kind: PointerDeviceKind.touch,
          globalPosition: const Offset(100, 200),
        ),
      );
      await tester.pumpAndSettle();

      final popup = tester.widget<Text>(find.text('in the beginning'));
      expect(popup.textDirection, TextDirection.rtl);
      expect(glossQueryService.glossLangCodes, ['eng']);
      GlossPopover.dismissActive();
      await tester.pump();
    },
  );

  testWidgets('gloss lookup and direction follow the gloss language setting', (
    tester,
  ) async {
    glossQueryService.glosses['w1'] = const Gloss(
      text: 'in the beginning',
      isAiGenerated: false,
    );
    resourceQueryService.textDirections.addAll({
      'eng': ResourceLanguageTextDirection.ltr,
      'spa': ResourceLanguageTextDirection.rtl,
    });

    await tester.pumpWidget(
      _wrap(
        VerseListItem(
          result: VerseResult(
            reference: reference,
            words: words,
            highlightedWordIds: const {},
          ),
          textDirection: TextDirection.rtl,
        ),
      ),
    );

    Future<void> tapFirstWord() async {
      final richTextFinder = find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText().contains('בְּרֵאשִׁ֖ית'),
      );
      final richText = tester.firstWidget<RichText>(richTextFinder);
      final rootSpan = richText.text as TextSpan;
      final verseSpan = rootSpan.children!.first as TextSpan;
      final firstSpan = verseSpan.children!.first as TextSpan;
      final recognizer = firstSpan.recognizer as TapGestureRecognizer;
      recognizer.onTapUp?.call(
        TapUpDetails(
          kind: PointerDeviceKind.touch,
          globalPosition: const Offset(100, 200),
        ),
      );
      await tester.pumpAndSettle();
    }

    await tapFirstWord();
    expect(
      tester.widget<Text>(find.text('in the beginning')).textDirection,
      TextDirection.ltr,
    );
    GlossPopover.dismissActive();
    await tester.pump();

    settings.glossLang.set('spa');
    await tester.pump();
    await tapFirstWord();

    expect(
      tester.widget<Text>(find.text('in the beginning')).textDirection,
      TextDirection.rtl,
    );
    expect(glossQueryService.glossLangCodes, ['eng', 'spa']);
    expect(resourceQueryService.textDirectionIds, ['eng', 'spa']);
    GlossPopover.dismissActive();
    await tester.pump();
  });

  testWidgets('tapping a word with a missing gloss shows no popup', (
    tester,
  ) async {
    glossQueryService.missing = true;
    await tester.pumpWidget(
      _wrap(
        VerseListItem(
          result: VerseResult(
            reference: reference,
            words: words,
            highlightedWordIds: const {},
          ),
          textDirection: TextDirection.rtl,
        ),
      ),
    );

    final richTextFinder = find.byWidgetPredicate(
      (widget) =>
          widget is RichText &&
          widget.text.toPlainText().contains('בְּרֵאשִׁ֖ית'),
    );
    final richText = tester.firstWidget<RichText>(richTextFinder);
    final rootSpan = richText.text as TextSpan;
    final verseSpan = rootSpan.children!.first as TextSpan;
    final firstSpan = verseSpan.children!.first as TextSpan;
    final recognizer = firstSpan.recognizer as TapGestureRecognizer;

    recognizer.onTapUp?.call(
      TapUpDetails(
        kind: PointerDeviceKind.touch,
        globalPosition: const Offset(100, 200),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('in the beginning'), findsNothing);
    expect(glossQueryService.glossLangCodes, ['eng']);
  });
}
