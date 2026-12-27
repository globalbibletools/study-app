import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/ui/section_gloss_language.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows the current language and reports the selected one', (
    tester,
  ) async {
    String? selected;
    final resources = [
      Resource(id: 'eng', type: ResourceType.gloss, resourceName: 'English'),
      Resource(id: 'spa', type: ResourceType.gloss, resourceName: 'Spanish'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: GlossLanguageSection(
            currentLanguageName: 'English',
            glossResources: resources,
            onSelected: (id) => selected = id,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gloss Language'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);

    await tester.tap(find.text('Gloss Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SimpleDialogOption, 'Spanish'));
    await tester.pumpAndSettle();

    expect(selected, 'spa');
  });
}
