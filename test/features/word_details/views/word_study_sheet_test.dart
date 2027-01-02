import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/app_state.dart';
import 'package:gbt/domains/audio/audio_service.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/word.dart';
import 'package:gbt/design/components/bottom_sheet_header.dart';
import 'package:gbt/domains/bible_core/bible_query_service.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/reader_view.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/features/app_guides/app_guides_view_model.dart';
import 'package:gbt/domains/resources/download_service.dart';
import 'package:gbt/domains/bible_core/gloss_query_service.dart';
import 'package:gbt/domains/bible_core/original_text_query_service.dart';
import 'package:gbt/domains/bible_core/lexicon_query_service.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/features/gloss_preview/sparkle_icon.dart';
import 'package:gbt/features/search/views/parallel_translations_sheet.dart';
import 'package:gbt/features/search/views/similar_verses_page.dart';
import 'package:gbt/features/word_details/views/word_study_bottom_sheet.dart';
import 'package:gbt/ui/messaging/ephemeral_message.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fixtures/bible_navigation_fixture.dart';
import '../../../fixtures/fake_audio_service.dart';
import '../../../fixtures/fake_messenger_view_model.dart';
import '../../../fixtures/fake_gloss_query_service.dart';
import '../../../fixtures/fake_resource_service.dart';
import '../../../fixtures/fakes.dart';
import '../../../fixtures/fake_resource_query_service.dart';

class _SheetHost extends StatelessWidget {
  const _SheetHost({
    required this.wordId,
    this.reader,
    this.showSimilarVerses = true,
  });

  final String wordId;
  final ReaderViewModel? reader;
  final bool showSimilarVerses;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              await WordStudyBottomSheet.show(
                context,
                wordId,
                showSimilarVerses: showSimilarVerses,
              );
              if (reader != null) reader!.flashWord(wordId);
            },
            child: const Text('open sheet'),
          ),
        ),
      ),
    );
  }
}

SelectableText _selectableText(WidgetTester tester, String text) {
  return tester.widget<SelectableText>(
    find.byWidgetPredicate(
      (widget) =>
          widget is SelectableText &&
          (widget.data == text || widget.textSpan?.toPlainText() == text),
    ),
  );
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsRepository settings;
  late FakeOriginalTextQueryService originalTextQueryService;
  late FakeGlossQueryService glossQueryService;
  late FakeLexiconQueryService lexiconQueryService;
  late FakeMessengerViewModel messenger;

  final hebrewWord = HebrewGreekWord(
    id: 'w-ruth',
    reference: const Reference(bookId: 8, chapter: 4, verse: 17),
    text: 'דָּוִד',
    strongsCode: 'H1732',
  );
  final greekWord = HebrewGreekWord(
    id: 'w-john',
    reference: const Reference(bookId: 43, chapter: 3, verse: 16),
    text: 'λόγος',
    strongsCode: 'G3056',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    getIt.registerSingleton<ResourceQueryService>(FakeResourceQueryService());

    settings = SettingsRepository();
    await settings.init();
    originalTextQueryService = FakeOriginalTextQueryService()
      ..word = hebrewWord
      ..strongsAndGrammar = ('H1732', 'N-mp');
    glossQueryService = FakeGlossQueryService()
      ..gloss = const Gloss(text: 'David', isAiGenerated: true);
    lexiconQueryService = FakeLexiconQueryService()
      ..meanings = [
        LexiconMeaning(
          lexId: 1000000000,
          grammar: 'proper noun',
          lemma: 'דָּוִד',
          definitionShort: 'King David',
          comments: 'A king of Israel',
          glosses: 'King',
        ),
      ];
    messenger = FakeMessengerViewModel();

    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<DownloadService>(FakeDownloadService());
    getIt.registerSingleton<ResourceService>(FakeResourceService());
    getIt.registerSingleton<BibleQueryService>(BibleQueryService());
    getIt.registerSingleton<AudioService>(FakeAudioService());
    getIt.registerSingleton<OriginalTextQueryService>(originalTextQueryService);
    getIt.registerSingleton<GlossQueryService>(glossQueryService);
    getIt.registerSingleton<LexiconQueryService>(lexiconQueryService);
    getIt.registerSingleton<ReadingSessionViewModel>(
      FakeReadingSessionViewModel(),
    );
    getIt.registerSingleton<AppGuidesViewModel>(FakeAppGuidesViewModel());
    getIt.registerSingleton<BibleNavigation>(createTestBibleNavigation());
    getIt.registerSingleton<AppState>(AppState());
    getIt.registerSingleton<MessengerViewModel>(messenger);
    getIt.registerLazySingleton<ReaderSettingsViewModel>(
      () => ReaderSettingsViewModel(),
    );
  });

  tearDown(() async {
    messenger.dispose();
    await getIt.reset();
  });

  testWidgets('renders the word study view with grammar, gloss, and lexicon', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const _SheetHost(wordId: 'w-ruth')));
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    expect(find.byType(ModalBottomSheet), findsOneWidget);
    expect(find.byType(WordStudyBottomSheet), findsOneWidget);
    expect(find.byType(BottomSheetHeader), findsOneWidget);

    final title = tester.widget<Text>(
      find.byKey(const ValueKey('wordStudyTitle')),
    );
    expect(title.textSpan?.toPlainText(), 'Word Study: דָּוִד');
    expect(title.maxLines, 1);
    expect(title.overflow, TextOverflow.ellipsis);

    expect(
      find.descendant(
        of: find.byType(WordStudyBottomSheet),
        matching: find.byType(Scaffold),
      ),
      findsNothing,
    );
    final sheetTheme = Theme.of(
      tester.element(find.byType(WordStudyBottomSheet)),
    );
    expect(
      sheetTheme.scaffoldBackgroundColor,
      lightTheme.scaffoldBackgroundColor,
    );
    expect(
      sheetTheme.appBarTheme.backgroundColor,
      lightTheme.appBarTheme.backgroundColor,
    );

    expect(find.byIcon(Icons.copy), findsOneWidget);
    expect(find.byIcon(Icons.list), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
    expect(
      tester.getCenter(find.byIcon(Icons.copy)).dx,
      lessThan(tester.getCenter(find.byIcon(Icons.list)).dx),
    );
    expect(find.byType(SparkleIconWidget), findsOneWidget);
    expect(
      tester
          .widget<SingleChildScrollView>(
            find.descendant(
              of: find.byType(WordStudyBottomSheet),
              matching: find.byType(SingleChildScrollView),
            ),
          )
          .padding,
      const EdgeInsets.all(16),
    );

    final grammar = _selectableText(tester, 'noun: masculine plural');
    expect(grammar.style?.fontSize, 12);
    expect(grammar.textAlign, TextAlign.left);

    final gloss = _selectableText(tester, 'David');
    expect(gloss.style?.fontSize, 14);
    expect(gloss.textAlign, TextAlign.left);
    expect(
      tester.getTopLeft(find.text('David')).dy,
      lessThan(tester.getTopLeft(find.text('noun: masculine plural')).dy),
    );

    await tester.tap(find.text('noun: masculine plural'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('King'), findsOneWidget);
    expect(find.text('A king of Israel'), findsOneWidget);
  });

  testWidgets('omits similar verses action when unavailable', (tester) async {
    await tester.pumpWidget(
      _wrap(const _SheetHost(wordId: 'w-ruth', showSimilarVerses: false)),
    );
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    expect(find.byType(ModalBottomSheet), findsOneWidget);
    expect(find.byType(WordStudyBottomSheet), findsOneWidget);
    expect(find.byIcon(Icons.copy), findsOneWidget);
    expect(find.byIcon(Icons.list), findsNothing);
    expect(_selectableText(tester, 'David').data, 'David');
    expect(find.text('King'), findsOneWidget);
    expect(find.text('A king of Israel'), findsOneWidget);
  });

  testWidgets('lexicon text roles scale by the settings multiplier', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'wordDetailsFontScale': 1.5});
    settings = SettingsRepository();
    await settings.init();
    getIt.unregister<SettingsRepository>();
    getIt.registerSingleton<SettingsRepository>(settings);

    await tester.pumpWidget(_wrap(const _SheetHost(wordId: 'w-ruth')));
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    final lemma = _selectableText(tester, 'דָּוִד');
    final lemmaGrammar = _selectableText(tester, '(proper noun)');
    final glosses = _selectableText(tester, 'King');
    final definition = _selectableText(tester, 'King David');
    final comments = _selectableText(tester, 'A king of Israel');
    final wordGloss = _selectableText(tester, 'David');
    final grammar = _selectableText(tester, 'noun: masculine plural');

    expect(lemma.style?.fontSize, 22.5);
    expect(lemmaGrammar.style?.fontSize, 18);
    expect(glosses.style?.fontSize, 21);
    expect(definition.style?.fontSize, 21);
    expect(comments.style?.fontSize, 21);
    expect(wordGloss.style?.fontSize, 21);
    expect(grammar.style?.fontSize, 18);
  });

  testWidgets('non-AI gloss uses the translate icon', (tester) async {
    glossQueryService.gloss = const Gloss(text: 'David', isAiGenerated: false);

    await tester.pumpWidget(_wrap(const _SheetHost(wordId: 'w-ruth')));
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    expect(find.byType(SparkleIconWidget), findsNothing);
    expect(find.byIcon(Icons.translate), findsOneWidget);
    final gloss = _selectableText(tester, 'David');
    expect(gloss.textAlign, TextAlign.left);
  });

  testWidgets('lemmas are separated more than meanings', (tester) async {
    lexiconQueryService.meanings = [
      LexiconMeaning(
        lexId: 1000000000,
        grammar: 'noun',
        lemma: 'דָּוִד',
        glosses: 'King',
      ),
      LexiconMeaning(
        lexId: 1000001000,
        grammar: 'noun',
        lemma: 'דָּוִד',
        glosses: 'Ruler',
      ),
      LexiconMeaning(
        lexId: 2000000000,
        grammar: 'verb',
        lemma: 'מָלַךְ',
        glosses: 'Reign',
      ),
    ];

    await tester.pumpWidget(_wrap(const _SheetHost(wordId: 'w-ruth')));
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    final meaningGap =
        tester.getTopLeft(find.text('Ruler')).dy -
        tester.getTopLeft(find.text('King')).dy;
    final lemmaGap =
        tester.getTopLeft(find.text('מָלַךְ')).dy -
        tester.getTopLeft(find.text('Ruler')).dy;
    expect(lemmaGap, greaterThan(meaningGap));
    expect(find.text('King'), findsOneWidget);
    expect(find.text('Ruler'), findsOneWidget);
    expect(find.text('Reign'), findsOneWidget);
  });

  testWidgets('Greek word title includes the original word', (tester) async {
    originalTextQueryService
      ..word = greekWord
      ..strongsAndGrammar = ('G3056', 'N....NFS');

    await tester.pumpWidget(_wrap(const _SheetHost(wordId: 'w-john')));
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    final title = tester.widget<Text>(
      find.byKey(const ValueKey('wordStudyTitle')),
    );
    expect(title.textSpan?.toPlainText(), 'Word Study: λόγος');
  });

  testWidgets('copy icon copies the word and tapping the title does not', (
    tester,
  ) async {
    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(_wrap(const _SheetHost(wordId: 'w-ruth')));
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('wordStudyTitle')));
    await tester.pump();
    expect(copiedText, isNull);
    expect(messenger.messages, isEmpty);

    await tester.tap(find.byIcon(Icons.copy));
    await tester.pump();

    expect(copiedText, 'דָּוִד');
    expect(messenger.messages, hasLength(1));
    expect(messenger.messages.single.severity, MessageSeverity.success);
    expect(messenger.messages.single.text, 'Word copied to clipboard');

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('missing word still opens the sheet with inactive copy', (
    tester,
  ) async {
    originalTextQueryService
      ..word = null
      ..strongsAndGrammar = ('H1732', 'Np-ms');
    var copyRequests = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') copyRequests++;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(_wrap(const _SheetHost(wordId: 'missing')));
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    expect(find.byType(ModalBottomSheet), findsOneWidget);
    expect(find.byType(WordStudyBottomSheet), findsOneWidget);
    final title = tester.widget<Text>(
      find.byKey(const ValueKey('wordStudyTitle')),
    );
    expect(title.textSpan?.toPlainText(), 'Word Study:');
    expect(find.byType(SelectableText), findsNothing);

    await tester.tap(find.byIcon(Icons.copy), warnIfMissed: false);
    await tester.pump();

    expect(copyRequests, 0);
    expect(messenger.messages, isEmpty);
  });

  testWidgets('loading failure shows the error message without opening sheet', (
    tester,
  ) async {
    originalTextQueryService.throwOnGetWord = true;

    await tester.pumpWidget(_wrap(const _SheetHost(wordId: 'w-ruth')));
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    expect(find.byType(ModalBottomSheet), findsNothing);
    expect(find.byType(WordStudyBottomSheet), findsNothing);
    expect(messenger.messages, hasLength(1));
    expect(messenger.messages.single.severity, MessageSeverity.error);
    expect(messenger.messages.single.text, 'Error loading content.');

    await tester.pump(const Duration(seconds: 9));
  });

  testWidgets(
    'similar verses opens as a full-screen dialog page route and back returns',
    (tester) async {
      await tester.pumpWidget(_wrap(const _SheetHost(wordId: 'w-ruth')));
      await tester.tap(find.text('open sheet'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.list));
      await tester.pumpAndSettle();

      expect(find.byType(SimilarVersesPage), findsOneWidget);
      final route =
          ModalRoute.of(tester.element(find.byType(SimilarVersesPage)))!
              as PageRoute<dynamic>;
      expect(route.fullscreenDialog, isTrue);
      expect(find.byType(CloseButton), findsOneWidget);
      expect(
        find.byType(WordStudyBottomSheet, skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(SimilarVersesPage),
          matching: find.byType(Scaffold),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();

      expect(find.byType(SimilarVersesPage), findsNothing);
      expect(find.byType(WordStudyBottomSheet), findsOneWidget);
      expect(find.byType(ModalBottomSheet), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(WordStudyBottomSheet), findsNothing);
      expect(find.byType(ModalBottomSheet), findsNothing);
    },
  );

  testWidgets(
    'parallel translations open above similar verses and close returns',
    (tester) async {
      await tester.pumpWidget(_wrap(const _SheetHost(wordId: 'w-ruth')));
      await tester.tap(find.text('open sheet'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.list));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.table_rows_outlined));
      await tester.pumpAndSettle();

      expect(find.byType(ParallelTranslationsSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ModalBottomSheet),
          matching: find.byType(ParallelTranslationsSheet),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: find.byType(ParallelTranslationsSheet),
          matching: find.byIcon(Icons.close),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ParallelTranslationsSheet), findsNothing);
      expect(find.byType(SimilarVersesPage), findsOneWidget);
    },
  );

  testWidgets('preview from similar verses opens on the root navigator', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const _SheetHost(wordId: 'w-ruth')));
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.list));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ruth 4:17'));
    await tester.pumpAndSettle();

    expect(find.byType(ReaderView), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ModalBottomSheet),
        matching: find.byType(ReaderView),
      ),
      findsNothing,
    );
  });

  testWidgets('barrier dismissal closes sheet and flashes the word on close', (
    tester,
  ) async {
    final reader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 8, chapter: 4, verse: 17),
    );
    addTearDown(reader.dispose);

    await tester.pumpWidget(
      _wrap(_SheetHost(wordId: 'w-ruth', reader: reader)),
    );
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();
    expect(find.byType(WordStudyBottomSheet), findsOneWidget);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(find.byType(WordStudyBottomSheet), findsNothing);
    expect(find.byType(ModalBottomSheet), findsNothing);
    expect(reader.flashedWordId.value, 'w-ruth');

    await tester.pump(const Duration(milliseconds: 1600));
    expect(reader.flashedWordId.value, isNull);
  });

  testWidgets('drag dismissal closes sheet and flashes the word on close', (
    tester,
  ) async {
    final reader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 8, chapter: 4, verse: 17),
    );
    addTearDown(reader.dispose);

    await tester.pumpWidget(
      _wrap(_SheetHost(wordId: 'w-ruth', reader: reader)),
    );
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    final handle = find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.constraints == BoxConstraints.tightFor(width: 40, height: 4),
    );
    await tester.drag(handle, const Offset(0, 500));
    await tester.pumpAndSettle();

    expect(find.byType(WordStudyBottomSheet), findsNothing);
    expect(find.byType(ModalBottomSheet), findsNothing);
    expect(reader.flashedWordId.value, 'w-ruth');
  });

  testWidgets('off-grid lexicon scale is clamped and snapped in the sheet', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'wordDetailsFontScale': 1.54});
    settings = SettingsRepository();
    await settings.init();
    getIt.unregister<SettingsRepository>();
    getIt.registerSingleton<SettingsRepository>(settings);

    await tester.pumpWidget(_wrap(const _SheetHost(wordId: 'w-ruth')));
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    final glosses = _selectableText(tester, 'King');
    final grammar = _selectableText(tester, 'noun: masculine plural');
    expect(glosses.style?.fontSize, 21);
    expect(grammar.style?.fontSize, 18);
  });
}
