import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/components/bottom_sheet_header.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/ui/reader_settings_bottom_sheet.dart';
import 'package:gbt/reader/ui/section_bible.dart';
import 'package:gbt/reader/ui/section_font_size.dart';
import 'package:gbt/reader/ui/section_gloss_language.dart';
import 'package:gbt/reader/ui/section_parallel_bible.dart';
import 'package:gbt/reader/ui/section_verse_layout.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fixtures/fake_resource_query_service.dart';

class _FakeResourceService extends Fake implements ResourceService {
  final Set<String> available = {};
  final List<String> acquisitions = [];

  @override
  Future<bool> resourceExists(ResourceType resourceType, String id) async {
    return available.contains('${resourceType.name}:$id');
  }

  @override
  Future<void> acquireResource(
    ResourceType type,
    String id, {
    bool respectDeclineCache = true,
  }) async {
    acquisitions.add('${type.name}:$id');
    if (!available.contains('${type.name}:$id')) {
      throw ResourceAcquisitionDeclinedException(type, id);
    }
  }
}

Future<void> _pumpAndOpen(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => ReaderSettingsBottomSheet.show(context),
            child: const Text('open settings'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open settings'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsRepository settings;
  late _FakeResourceService resourceService;
  late ReaderSettingsViewModel settingsViewModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    settings = SettingsRepository();
    await settings.init();
    resourceService = _FakeResourceService();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<ResourceQueryService>(
      FakeResourceQueryService(
        resources: [
          Resource(
            id: 'eng_bsb',
            type: ResourceType.bible,
            resourceName: 'BSB',
          ),
          Resource(
            id: 'spa_blm',
            type: ResourceType.bible,
            resourceName: 'Spanish',
          ),
          Resource(
            id: 'eng',
            type: ResourceType.gloss,
            resourceName: 'English',
          ),
          Resource(
            id: 'spa',
            type: ResourceType.gloss,
            resourceName: 'Spanish',
          ),
        ],
      ),
    );
    settingsViewModel = ReaderSettingsViewModel();
    getIt.registerSingleton<ReaderSettingsViewModel>(settingsViewModel);
    await pumpEventQueue();
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('shows all reader settings in the shared bottom sheet', (
    tester,
  ) async {
    await _pumpAndOpen(tester);

    expect(find.byType(ModalBottomSheet), findsOneWidget);
    expect(find.byType(ReaderSettingsBottomSheet), findsOneWidget);
    expect(find.byType(BottomSheetHeader), findsOneWidget);
    expect(find.text('Reader Settings'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ReaderSettingsBottomSheet),
        matching: find.byType(Scaffold),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(ReaderSettingsBottomSheet),
        matching: find.byType(AppBar),
      ),
      findsNothing,
    );

    expect(find.byType(ParallelBibleSection), findsOneWidget);
    expect(find.byType(GlossLanguageSection), findsOneWidget);
    expect(find.byType(BibleSection), findsOneWidget);
    expect(find.byType(VerseLayoutSection), findsOneWidget);
    expect(find.byType(FontSizeSection), findsOneWidget);
    expect(find.text('Parallel Bible'), findsOneWidget);
    expect(find.text('Gloss Language'), findsOneWidget);
    expect(find.text('Bible Translation'), findsOneWidget);
    expect(find.text('Verse Layout'), findsOneWidget);
    expect(find.text('Text size'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Not set'), findsNothing);

    expect(
      tester.getTopLeft(find.byType(ParallelBibleSection)).dy,
      lessThan(tester.getTopLeft(find.byType(GlossLanguageSection)).dy),
    );
  });

  testWidgets('toggles the parallel Bible switch in the sheet', (tester) async {
    await _pumpAndOpen(tester);

    final switchFinder = find.byType(Switch);
    expect(switchFinder, findsOneWidget);
    expect(tester.widget<Switch>(switchFinder).value, isFalse);

    await tester.tap(switchFinder);
    await tester.pumpAndSettle();

    expect(settingsViewModel.parallelBibleEnabled, isTrue);
    expect(tester.widget<Switch>(switchFinder).value, isTrue);

    await tester.tap(switchFinder);
    await tester.pumpAndSettle();

    expect(settingsViewModel.parallelBibleEnabled, isFalse);
    expect(tester.widget<Switch>(switchFinder).value, isFalse);
  });

  testWidgets('changes Bible translation and reflects it in the sheet', (
    tester,
  ) async {
    resourceService.available.add('bible:spa_blm');
    await _pumpAndOpen(tester);

    await tester.tap(find.text('Bible Translation'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SimpleDialogOption, 'Spanish'));
    await tester.pumpAndSettle();

    expect(settings.currentBible.value, 'spa_blm');
    expect(find.text('Spanish'), findsOneWidget);
    expect(resourceService.acquisitions, ['bible:spa_blm']);
  });

  testWidgets('acquires and selects a gloss language', (tester) async {
    resourceService.available.add('gloss:spa');
    await _pumpAndOpen(tester);

    await tester.tap(find.text('Gloss Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SimpleDialogOption, 'Spanish'));
    await tester.pumpAndSettle();

    expect(settings.glossLang.value, 'spa');
    expect(find.text('Spanish'), findsOneWidget);
    expect(resourceService.acquisitions, ['gloss:spa']);
  });

  testWidgets('changes verse layout and reflects it in the sheet', (
    tester,
  ) async {
    await _pumpAndOpen(tester);

    await tester.tap(find.text('Verse Layout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verse per line').last);
    await tester.pumpAndSettle();

    expect(settings.verseLayout.value, VerseLayout.versePerLine);
    expect(find.text('Verse per line'), findsOneWidget);
  });

  testWidgets('opens font size preview and persists the saved scale', (
    tester,
  ) async {
    await _pumpAndOpen(tester);

    await tester.tap(find.text('Text size'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Greek'));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsOneWidget);

    final slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChanged!(1.3);
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(settings.greekFontScale.value, 1.3);
    expect(find.text('1.3x'), findsOneWidget);
  });
}
