import 'package:flutter/gestures.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/domains/resources/resource_language.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/common/word_popup.dart';
import 'package:gbt/word_study/ui/verse_results_list.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fixtures/fake_gloss_repository.dart';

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

  late FakeGlossRepository glossRepository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    final settings = SettingsRepository();
    await settings.init();
    getIt.registerSingleton<SettingsRepository>(settings);
    glossRepository = FakeGlossRepository(
      glosses: {
        'w1': const GlossResult(
          gloss: 'in the beginning',
          isAiGenerated: false,
        ),
      },
      directions: {'eng': ResourceLanguageTextDirection.rtl},
    );
    getIt.registerSingleton<GlossRepository>(glossRepository);
  });

  tearDown(WordPopup.dismissActive);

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
    'tapping a word shows its gloss popup with the passed direction',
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
            glossTextDirection: TextDirection.rtl,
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
      expect(glossRepository.glossLangCodes, ['eng']);
      WordPopup.dismissActive();
      await tester.pump();
    },
  );

  testWidgets('tapping a word with a missing gloss shows no popup', (
    tester,
  ) async {
    glossRepository.missing = true;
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
    expect(glossRepository.glossLangCodes, ['eng']);
  });
}
