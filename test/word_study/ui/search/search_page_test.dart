import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/gloss/gloss_service.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/word_study/ui/components/verse_results_list.dart';
import 'package:gbt/word_study/ui/search/search.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes.dart';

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

  late FakeWordStudyHebrewGreekDatabase hebrewGreekDatabase;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'useSystemKeyboard': true});
    await getIt.reset();

    final settings = UserSettings();
    await settings.init();
    hebrewGreekDatabase = FakeWordStudyHebrewGreekDatabase()
      ..searchReferences = const [
        Reference(bookId: 8, chapter: 4, verse: 17),
        Reference(bookId: 8, chapter: 4, verse: 22),
      ];
    getIt.registerSingleton<UserSettings>(settings);
    getIt.registerSingleton<HebrewGreekDatabase>(hebrewGreekDatabase);
    getIt.registerSingleton<GlossService>(FakeGlossService());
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
}
