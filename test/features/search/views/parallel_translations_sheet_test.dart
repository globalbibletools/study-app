import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/components/bottom_sheet_header.dart';
import 'package:gbt/domains/bible_core/bible_query_service.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/domains/bible_core/original_text_query_service.dart';
import 'package:gbt/domains/bible_core/gloss_query_service.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/features/search/similar_verses_view_model.dart';
import 'package:gbt/features/search/views/parallel_translations_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fixtures/fake_gloss_query_service.dart';
import '../../../fixtures/fake_resource_query_service.dart';
import '../../../fixtures/fake_resource_service.dart';
import '../../../fixtures/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testWord = 'דָּוִד';
  const testStrongsCode = 'H1732';

  late SettingsRepository settings;
  late FakeResourceService resourceService;
  late FakeResourceQueryService resourceQueryService;

  final testBibles = [
    Resource(
      id: 'eng_ult',
      type: ResourceType.bible,
      resourceName: 'Unlocked Literal Translation',
      creatorName: 'Door43 World Missions Community',
      installableDetails: const InstallableDetails(
        serverState: ServerState.available,
        serverUpdatedAt: '2023-01-01',
        sha256: 'abc',
        size: 1000,
        url: 'http://example.com',
        installState: InstallState.installed,
      ),
    ),
    Resource(
      id: 'eng_bsb',
      type: ResourceType.bible,
      resourceName: 'Berean Standard Bible',
      creatorName: 'Berean Bible Translation Committee',
      installableDetails: const InstallableDetails(
        serverState: ServerState.available,
        serverUpdatedAt: '2023-01-01',
        sha256: 'def',
        size: 1000,
        url: 'http://example.com',
        installState: InstallState.installed,
      ),
    ),
  ];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();

    settings = SettingsRepository();
    await settings.init();
    resourceService = FakeResourceService();
    resourceQueryService = FakeResourceQueryService(resources: testBibles);
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<OriginalTextQueryService>(
      FakeOriginalTextQueryService(),
    );
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<ResourceQueryService>(resourceQueryService);
    getIt.registerSingleton<BibleQueryService>(BibleQueryService());
    getIt.registerSingleton<GlossQueryService>(FakeGlossQueryService());
  });

  tearDown(() async {
    await getIt.reset();
  });

  Widget wrap(Widget home) {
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

  Future<SimilarVersesViewModel> createViewModel() async {
    return SimilarVersesViewModel.create(testWord, testStrongsCode);
  }

  testWidgets('renders available translations and toggles selection', (
    tester,
  ) async {
    final viewModel = await createViewModel();
    addTearDown(viewModel.dispose);
    await getIt.reset();

    await tester.pumpWidget(
      wrap(Scaffold(body: ParallelTranslationsSheet(viewModel: viewModel))),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheetHeader), findsOneWidget);
    expect(find.text('Parallel Translations'), findsOneWidget);
    expect(find.text('Unlocked Literal Translation'), findsOneWidget);
    expect(find.text('Berean Standard Bible'), findsOneWidget);

    expect(settings.occurrenceParallelBibles.value, isEmpty);

    await tester.tap(find.text('Unlocked Literal Translation'));
    await tester.pumpAndSettle();

    expect(settings.occurrenceParallelBibles.value, ['eng_ult']);
    expect(viewModel.isBibleSelected('eng_ult'), isTrue);

    await tester.tap(find.text('Berean Standard Bible'));
    await tester.pumpAndSettle();

    expect(
      settings.occurrenceParallelBibles.value,
      containsAll(['eng_ult', 'eng_bsb']),
    );

    await tester.tap(find.text('Unlocked Literal Translation'));
    await tester.pumpAndSettle();

    expect(settings.occurrenceParallelBibles.value, ['eng_bsb']);
  });

  testWidgets('acquisition decline leaves selection unchanged', (tester) async {
    final notInstalled = Resource(
      id: 'eng_ult',
      type: ResourceType.bible,
      resourceName: 'Unlocked Literal Translation',
      installableDetails: const InstallableDetails(
        serverState: ServerState.available,
        serverUpdatedAt: '2023-01-01',
        sha256: 'abc',
        size: 1000,
        url: 'http://example.com',
        installState: InstallState.notInstalled,
      ),
    );
    resourceService = FakeResourceService(
      acquireError: const ResourceAcquisitionDeclinedException(
        ResourceType.bible,
        'eng_ult',
      ),
    );
    resourceQueryService = FakeResourceQueryService(resources: [notInstalled]);
    getIt.unregister<ResourceService>();
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.unregister<ResourceQueryService>();
    getIt.registerSingleton<ResourceQueryService>(resourceQueryService);
    getIt.unregister<BibleQueryService>();
    getIt.registerSingleton<BibleQueryService>(BibleQueryService());

    final viewModel = await createViewModel();
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      wrap(Scaffold(body: ParallelTranslationsSheet(viewModel: viewModel))),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.download), findsOneWidget);

    await tester.tap(find.byIcon(Icons.download));
    await tester.pumpAndSettle();

    expect(settings.occurrenceParallelBibles.value, isEmpty);
    expect(viewModel.isBibleSelected('eng_ult'), isFalse);
    expect(find.byIcon(Icons.download), findsOneWidget);
  });

  testWidgets(
    'successful acquisition persists and updates install state from stream',
    (tester) async {
      final notInstalled = Resource(
        id: 'eng_ult',
        type: ResourceType.bible,
        resourceName: 'Unlocked Literal Translation',
        installableDetails: const InstallableDetails(
          serverState: ServerState.available,
          serverUpdatedAt: '2023-01-01',
          sha256: 'abc',
          size: 1000,
          url: 'http://example.com',
          installState: InstallState.notInstalled,
        ),
      );
      final installed = Resource(
        id: 'eng_ult',
        type: ResourceType.bible,
        resourceName: 'Unlocked Literal Translation',
        installableDetails: const InstallableDetails(
          serverState: ServerState.available,
          serverUpdatedAt: '2023-01-01',
          sha256: 'abc',
          size: 1000,
          url: 'http://example.com',
          installState: InstallState.installed,
        ),
      );
      resourceService = FakeResourceService();
      resourceQueryService = FakeResourceQueryService(
        resources: [notInstalled],
      );
      resourceService.onAcquired = (type, id) {
        if (type == ResourceType.bible && id == 'eng_ult') {
          resourceQueryService.setResources(ResourceType.bible, [installed]);
        }
      };
      getIt.unregister<ResourceService>();
      getIt.registerSingleton<ResourceService>(resourceService);
      getIt.unregister<ResourceQueryService>();
      getIt.registerSingleton<ResourceQueryService>(resourceQueryService);
      getIt.unregister<BibleQueryService>();
      getIt.registerSingleton<BibleQueryService>(BibleQueryService());

      final viewModel = await createViewModel();
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(
        wrap(Scaffold(body: ParallelTranslationsSheet(viewModel: viewModel))),
      );
      await tester.pumpAndSettle();

      expect(resourceQueryService.resourceWatcherCount(ResourceType.bible), 1);

      await tester.tap(find.byIcon(Icons.download));
      await tester.pumpAndSettle();

      expect(resourceService.acquiredIds, ['eng_ult']);
      expect(settings.occurrenceParallelBibles.value, ['eng_ult']);
      expect(viewModel.isBibleSelected('eng_ult'), isTrue);
      expect(
        viewModel.availableBibles.single.installableDetails?.installState,
        InstallState.installed,
      );
      expect(find.byIcon(Icons.download), findsNothing);
    },
  );
}
