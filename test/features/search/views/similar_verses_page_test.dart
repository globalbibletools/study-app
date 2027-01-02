import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/app_state.dart';
import 'package:gbt/domains/audio/audio_service.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/bible_query_service.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/ui/reader_view.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/features/app_guides/app_guides_view_model.dart';
import 'package:gbt/domains/resources/download_service.dart';
import 'package:gbt/domains/bible_core/gloss_query_service.dart';
import 'package:gbt/domains/bible_core/original_text_query_service.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/features/search/components/verse_results_list.dart';
import 'package:gbt/features/search/similar_verses_view_model.dart';
import 'package:gbt/features/search/views/similar_verses_page.dart';
import 'package:gbt/ui/messaging/ephemeral_message.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fixtures/bible_navigation_fixture.dart';
import '../../../fixtures/fake_audio_service.dart';
import '../../../fixtures/fake_messenger_view_model.dart';
import '../../../fixtures/fake_gloss_query_service.dart';
import '../../../fixtures/fake_resource_service.dart';
import '../../../fixtures/fakes.dart';
import '../../../fixtures/fake_resource_query_service.dart';

class _GatedOriginalTextQueryService extends FakeOriginalTextQueryService {
  final loadGate = Completer<void>();

  @override
  Future<int> countVersesForStrongsCode(String strongsCode) async {
    await loadGate.future;
    return super.countVersesForStrongsCode(strongsCode);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeOriginalTextQueryService originalTextQueryService;
  late FakeMessengerViewModel messenger;

  const testWord = 'דָּוִד';
  const testStrongsCode = 'H1732';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    getIt.registerSingleton<ResourceQueryService>(FakeResourceQueryService());

    final settings = SettingsRepository();
    await settings.init();
    originalTextQueryService = FakeOriginalTextQueryService();
    messenger = FakeMessengerViewModel();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<DownloadService>(FakeDownloadService());
    getIt.registerSingleton<ResourceService>(FakeResourceService());
    getIt.registerSingleton<BibleQueryService>(BibleQueryService());
    getIt.registerSingleton<AudioService>(FakeAudioService());
    getIt.registerSingleton<OriginalTextQueryService>(originalTextQueryService);
    getIt.registerSingleton<GlossQueryService>(FakeGlossQueryService());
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
      home: Material(child: home),
    );
  }

  Future<SimilarVersesViewModel> createViewModel() async {
    return SimilarVersesViewModel.create(testWord, testStrongsCode);
  }

  testWidgets('renders root title and table rows icon button', (tester) async {
    final viewModel = await createViewModel();
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(wrap(SimilarVersesPage(viewModel: viewModel)));
    await tester.pumpAndSettle();

    expect(find.text('דּוֹד'), findsOneWidget);
    expect(find.byIcon(Icons.table_rows_outlined), findsOneWidget);
    expect(find.byType(VerseListItem), findsOneWidget);
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.centerTitle, isFalse);
  });

  testWidgets('renders one ListenableBuilder around the page', (tester) async {
    final viewModel = await createViewModel();
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(wrap(SimilarVersesPage(viewModel: viewModel)));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(SimilarVersesPage),
        matching: find.byType(ListenableBuilder),
      ),
      findsOneWidget,
    );
  });

  testWidgets('tapping reference pushes preview on the root navigator', (
    tester,
  ) async {
    final viewModel = await createViewModel();
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      wrap(
        Navigator(
          onGenerateRoute: (settings) => MaterialPageRoute(
            builder: (_) => SimilarVersesPage(viewModel: viewModel),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final rootNavigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    final nestedNavigator = tester.state<NavigatorState>(
      find.byType(Navigator).last,
    );
    expect(rootNavigator.canPop(), isFalse);
    expect(nestedNavigator.canPop(), isFalse);

    await tester.tap(find.text('Ruth 4:17'));
    await tester.pumpAndSettle();

    expect(find.byType(ReaderView), findsOneWidget);
    expect(rootNavigator.canPop(), isTrue);
    expect(nestedNavigator.canPop(), isFalse);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.byType(ReaderView), findsNothing);
    expect(find.byType(SimilarVersesPage), findsOneWidget);
  });

  testWidgets('back from preview preserves list scroll state', (tester) async {
    originalTextQueryService.references = [
      for (var verse = 1; verse <= 30; verse++)
        Reference(bookId: 8, chapter: 4, verse: verse),
    ];
    final viewModel = await createViewModel();
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Material(
                      child: SimilarVersesPage(viewModel: viewModel),
                    ),
                  ),
                );
              },
              child: const Text('Open Similar'),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Similar'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();

    final beforeOffset = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;
    expect(beforeOffset, greaterThan(0));

    await tester.tap(find.byIcon(Icons.arrow_outward).hitTestable().first);
    await tester.pumpAndSettle();

    expect(find.byType(ReaderView), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.byType(SimilarVersesPage), findsOneWidget);
    final afterOffset = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;
    expect(afterOffset, beforeOffset);
  });

  testWidgets('search selection switches between root and exact results', (
    tester,
  ) async {
    originalTextQueryService
      ..references = const [
        Reference(bookId: 8, chapter: 4, verse: 17),
        Reference(bookId: 8, chapter: 4, verse: 22),
      ]
      ..exactReferences = const [Reference(bookId: 8, chapter: 4, verse: 17)];
    final viewModel = await createViewModel();
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(wrap(SimilarVersesPage(viewModel: viewModel)));
    await tester.pumpAndSettle();

    expect(find.byType(VerseListItem), findsNWidgets(2));

    await tester.tap(find.text('Exact'));
    await tester.pumpAndSettle();

    expect(viewModel.searchType, SearchType.exact);
    expect(find.byType(VerseListItem), findsOneWidget);

    await tester.tap(find.text('Root'));
    await tester.pumpAndSettle();

    expect(viewModel.searchType, SearchType.root);
    expect(find.byType(VerseListItem), findsNWidgets(2));
  });

  testWidgets('switching search type resets scroll to the beginning', (
    tester,
  ) async {
    final references = [
      for (var verse = 1; verse <= 60; verse++)
        Reference(bookId: 8, chapter: 4, verse: verse),
    ];
    originalTextQueryService
      ..references = references
      ..exactReferences = references;
    final viewModel = await createViewModel();
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(wrap(SimilarVersesPage(viewModel: viewModel)));
    await tester.pumpAndSettle();

    ScrollPosition currentPosition() =>
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    for (var i = 0; i < 3; i++) {
      final position = currentPosition();
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
    }
    expect(currentPosition().pixels, greaterThan(500));

    await tester.tap(find.text('Exact'));
    await tester.pumpAndSettle();
    expect(viewModel.searchType, SearchType.exact);
    expect(currentPosition().pixels, 0);

    for (var i = 0; i < 3; i++) {
      final position = currentPosition();
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
    }
    expect(currentPosition().pixels, greaterThan(500));

    await tester.tap(find.text('Root'));
    await tester.pumpAndSettle();
    expect(viewModel.searchType, SearchType.root);
    expect(currentPosition().pixels, 0);
  });

  testWidgets('failed navigation shows error without opening page', (
    tester,
  ) async {
    originalTextQueryService.throwOnReferences = true;

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => SimilarVersesPage.navigateTo(
                context,
                testWord,
                testStrongsCode,
              ),
              child: const Text('Open Similar'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Similar'));
    await tester.pumpAndSettle();

    expect(find.byType(SimilarVersesPage), findsNothing);
    expect(messenger.messages, hasLength(1));
    expect(messenger.messages.single.severity, MessageSeverity.error);
    expect(messenger.messages.single.text, 'Error loading content.');

    await tester.pump(const Duration(seconds: 9));
  });

  testWidgets('navigateTo opens a full-screen dialog route on root navigator', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => SimilarVersesPage.navigateTo(
                context,
                testWord,
                testStrongsCode,
              ),
              child: const Text('Open Similar'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Similar'));
    await tester.pumpAndSettle();

    expect(find.byType(SimilarVersesPage), findsOneWidget);
    final route =
        ModalRoute.of(tester.element(find.byType(SimilarVersesPage)))!
            as PageRoute<dynamic>;
    expect(route.fullscreenDialog, isTrue);

    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(SimilarVersesPage), findsNothing);
  });

  testWidgets('navigateTo disposes view model when context unmounts', (
    tester,
  ) async {
    final gated = _GatedOriginalTextQueryService();
    getIt.unregister<OriginalTextQueryService>();
    getIt.registerSingleton<OriginalTextQueryService>(gated);

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => SimilarVersesPage.navigateTo(
                context,
                testWord,
                testStrongsCode,
              ),
              child: const Text('Open Similar'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Similar'));
    await tester.pump();
    await tester.pumpWidget(wrap(const SizedBox()));
    gated.loadGate.complete();
    await tester.pumpAndSettle();

    expect(find.byType(SimilarVersesPage), findsNothing);
    expect(messenger.messages, isEmpty);
  });

  testWidgets('disposing the page disposes its view model', (tester) async {
    final viewModel = await createViewModel();

    await tester.pumpWidget(wrap(SimilarVersesPage(viewModel: viewModel)));
    await tester.pumpAndSettle();

    await tester.pumpWidget(wrap(const SizedBox()));
    await tester.pumpAndSettle();

    expect(() => viewModel.addListener(() {}), throwsFlutterError);
  });

  testWidgets('navigation failure disposes the loaded view model', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      Localizations(
        locale: const Locale('en'),
        delegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        child: Builder(
          builder: (builderContext) {
            context = builderContext;
            return const SizedBox();
          },
        ),
      ),
    );

    await expectLater(
      SimilarVersesPage.navigateTo(context, testWord, testStrongsCode),
      throwsA(isA<FlutterError>()),
    );

    expect(find.byType(SimilarVersesPage), findsNothing);
    expect(messenger.messages, isEmpty);
  });
}
