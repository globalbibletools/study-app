import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/app_state.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/features/settings/section_language.dart';
import 'package:gbt/features/settings/section_theme.dart';
import 'package:gbt/features/settings/settings_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    final settings = SettingsRepository();
    await settings.init();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<AppState>(AppState());
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('settings page keeps only language and theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SettingsPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LanguageSection), findsOneWidget);
    expect(find.byType(ThemeSection), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);

    expect(find.text('Gloss Language'), findsNothing);
    expect(find.text('Bible Translation'), findsNothing);
    expect(find.text('Verse Layout'), findsNothing);
    expect(find.text('Text size'), findsNothing);
  });
}
