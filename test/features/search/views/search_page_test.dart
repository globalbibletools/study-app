import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:database_builder/database_builder.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/domains/bible_core/gloss_query_service.dart';
import 'package:gbt/domains/bible_core/original_text_query_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/features/search/components/hebrew_greek_keyboard.dart';
import 'package:gbt/features/search/components/verse_results_list.dart';
import 'package:gbt/features/search/views/search_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fixtures/fake_gloss_query_service.dart';
import '../../../fixtures/fakes.dart';

class _GatedSearchDatabase extends FakeOriginalTextQueryService {
  final countGate = Completer<void>();

  @override
  Future<int> countSearchVersesByNormalizedWords(
    List<String> normalizedWords,
  ) async {
    await countGate.future;
    return super.countSearchVersesByNormalizedWords(normalizedWords);
  }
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

  late FakeOriginalTextQueryService originalTextQueryService;
  late SettingsRepository settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'useSystemKeyboard': true});
    await getIt.reset();

    settings = SettingsRepository();
    await settings.init();
    originalTextQueryService = FakeOriginalTextQueryService()
      ..searchReferences = const [
        Reference(bookId: 8, chapter: 4, verse: 17),
        Reference(bookId: 8, chapter: 4, verse: 22),
      ];
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<OriginalTextQueryService>(originalTextQueryService);
    getIt.registerSingleton<GlossQueryService>(FakeGlossQueryService());
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('submitting a search composes the shared results list', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const SearchPage()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'דָּוִד');
    await tester.tap(find.widgetWithText(Button, 'Search'));
    await tester.pumpAndSettle();

    expect(find.byType(VerseResultsList), findsOneWidget);
    expect(find.byType(VerseListItem), findsNWidgets(2));
    expect(find.text('2 results'), findsOneWidget);
    expect(find.text('Ruth 4:17'), findsOneWidget);
    expect(find.text('Ruth 4:22'), findsOneWidget);
  });

  testWidgets('shows searching state until the result count resolves', (
    tester,
  ) async {
    final gated = _GatedSearchDatabase()
      ..searchReferences = const [
        Reference(bookId: 8, chapter: 4, verse: 17),
        Reference(bookId: 8, chapter: 4, verse: 22),
      ];
    getIt.unregister<OriginalTextQueryService>();
    getIt.registerSingleton<OriginalTextQueryService>(gated);

    await tester.pumpWidget(_wrap(const SearchPage()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'דָּוִד');
    await tester.tap(find.widgetWithText(Button, 'Search'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(VerseResultsList), findsNothing);

    gated.countGate.complete();
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(VerseResultsList), findsOneWidget);
    expect(find.text('2 results'), findsOneWidget);
  });

  testWidgets('disposing the page is safe while a search is in flight', (
    tester,
  ) async {
    final gated = _GatedSearchDatabase();
    getIt.unregister<OriginalTextQueryService>();
    getIt.registerSingleton<OriginalTextQueryService>(gated);

    await tester.pumpWidget(_wrap(const SearchPage()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'דָּוִד');
    await tester.tap(find.widgetWithText(Button, 'Search'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpWidget(_wrap(const SizedBox()));
    gated.countGate.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
  testWidgets('shows the in-app keyboard below the field when enabled', (
    tester,
  ) async {
    await settings.shouldUseSystemKeyboard.set(false);
    await tester.pumpWidget(_wrap(const SearchPage()));
    await tester.pumpAndSettle();

    expect(find.byType(HebrewGreekKeyboard), findsOneWidget);
    final fieldRect = tester.getRect(find.byType(TextFormField));
    final keyboardRect = tester.getRect(find.byType(HebrewGreekKeyboard));
    expect(keyboardRect.top, closeTo(fieldRect.bottom, 0.1));
  });

  testWidgets('typing on the in-app keyboard updates the field and search', (
    tester,
  ) async {
    await settings.shouldUseSystemKeyboard.set(false);
    await tester.pumpWidget(_wrap(const SearchPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ד'));
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isNotEmpty);

    await tester.tap(find.widgetWithText(Button, 'Search'));
    await tester.pumpAndSettle();

    expect(find.byType(VerseResultsList), findsOneWidget);
    expect(find.text('2 results'), findsOneWidget);
  });

  testWidgets('tapping a candidate replaces the word at the cursor', (
    tester,
  ) async {
    await settings.shouldUseSystemKeyboard.set(false);
    originalTextQueryService.wordPrefixes = ['דָּוִד', 'דָּבָר', 'דֶּרֶךְ'];
    await tester.pumpWidget(_wrap(const SearchPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ד'));
    await tester.pumpAndSettle();

    final candidateLabel = fixFinalForms('דָּבָר');
    await tester.tap(find.text(candidateLabel));
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, candidateLabel);
    expect(find.byType(HebrewGreekKeyboard), findsOneWidget);
  });

  testWidgets('changing keyboard language clears the field and results', (
    tester,
  ) async {
    await settings.shouldUseSystemKeyboard.set(false);
    await tester.pumpWidget(_wrap(const SearchPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ד'));
    await tester.pump();
    await tester.tap(find.widgetWithText(Button, 'Search'));
    await tester.pumpAndSettle();
    expect(find.byType(VerseResultsList), findsOneWidget);

    await tester.tap(find.byType(TextFormField));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.language));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
    expect(find.byType(VerseResultsList), findsNothing);
    expect(
      tester
          .widget<HebrewGreekKeyboard>(find.byType(HebrewGreekKeyboard))
          .isHebrew,
      isFalse,
    );
  });

  testWidgets('the app bar button toggles the in-app keyboard', (tester) async {
    await tester.pumpWidget(_wrap(const SearchPage()));
    await tester.pumpAndSettle();
    expect(find.byType(HebrewGreekKeyboard), findsNothing);

    await tester.tap(find.byIcon(Icons.keyboard_hide_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(HebrewGreekKeyboard), findsOneWidget);
    expect(settings.shouldUseSystemKeyboard.value, isFalse);
  });
}
