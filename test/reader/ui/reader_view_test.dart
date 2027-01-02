import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/bible_core/audio_query_service.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/word.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/reader_app_bar.dart';
import 'package:gbt/reader/ui/bible_panel/bible_panel.dart';
import 'package:gbt/reader/ui/reader_body.dart';
import 'package:gbt/reader/ui/reader_settings_bottom_sheet.dart';
import 'package:gbt/reader/ui/reader_view.dart';
import 'package:gbt/domains/reading_plans/reading_plan_read_models.dart';
import 'package:gbt/features/reading_session/components/book_completed_overlay.dart';
import 'package:gbt/features/reading_session/components/goal_reached_overlay.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/features/reading_session/components/reading_session_hud.dart';
import 'package:gbt/services/app_guide/global_rect.dart';
import 'package:gbt/domains/bible_core/bible_query_service.dart';
import 'package:gbt/domains/bible_core/original_text_query_service.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/ui/home/appbar/reference_chooser/reference_chooser.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fixtures/bible_navigation_fixture.dart';
import '../../fixtures/fake_audio_query_service.dart';
import '../../fixtures/fake_bible_query_service.dart';
import '../../fixtures/fake_resource_service.dart';
import '../../fixtures/fake_messenger_view_model.dart';
import '../../fixtures/fake_resource_query_service.dart';

class _FakeOriginalTextQueryService implements OriginalTextQueryService {
  @override
  Future<List<HebrewGreekWord>> getChapter(int bookId, int chapter) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeReadingSessionViewModel extends ChangeNotifier
    implements ReadingSessionViewModel {
  bool disposed = false;
  void Function(Reference)? navigationTarget;

  @override
  bool get hasActiveSession => false;

  @override
  bool get hudVisible => false;

  @override
  SessionRuntime? get sessionRuntime => null;

  @override
  ReadingPlanConfig? get planConfig => null;

  @override
  ReadingSessionChapterViewModel? chapterViewModel(int bookId, int chapter) =>
      null;

  @override
  void attachNavigationTarget(void Function(Reference)? navigateTo) {
    navigationTarget = navigateTo;
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeResourceQueryService resourceQueryService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    resourceQueryService = FakeResourceQueryService();
    getIt.registerSingleton<ResourceQueryService>(resourceQueryService);

    final userSettings = SettingsRepository();
    await userSettings.init();
    getIt.registerSingleton<SettingsRepository>(userSettings);
    getIt.registerSingleton<BibleNavigation>(createTestBibleNavigation());
    getIt.registerSingleton<AudioQueryService>(FakeAudioQueryService());
    getIt.registerSingleton<OriginalTextQueryService>(
      _FakeOriginalTextQueryService(),
    );
    getIt.registerSingleton<MessengerViewModel>(FakeMessengerViewModel());
    getIt.registerSingleton<ResourceService>(FakeResourceService());
    getIt.registerSingleton<BibleQueryService>(FakeBibleQueryService());
    getIt.registerSingleton<ReadingSessionViewModel>(
      _FakeReadingSessionViewModel(),
    );
    getIt.registerLazySingleton<ReaderSettingsViewModel>(
      () => ReaderSettingsViewModel(),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('preview renders reference, flashes it, and pops cleanly', (
    tester,
  ) async {
    const previewReference = Reference(bookId: 43, chapter: 3, verse: 16);
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          const ReaderView.preview(reference: previewReference),
                    ),
                  );
                },
                child: const Text('open preview'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open preview'));
    await tester.pumpAndSettle();

    expect(find.text('John 3:16'), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byIcon(Icons.menu), findsNothing);
    expect(find.byIcon(Icons.book_rounded), findsNothing);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    expect(find.byIcon(Icons.splitscreen), findsNothing);
    expect(find.byIcon(Icons.tune), findsOneWidget);
    expect(find.byTooltip('Reader Settings'), findsOneWidget);
    expect(find.byType(GlobalRectReporter), findsNothing);
    expect(find.byType(ReadingSessionHud), findsNothing);
    expect(find.byType(GoalReachedOverlay), findsNothing);
    expect(find.byType(BookCompletedOverlay), findsNothing);

    final previewBody = tester.widget<ReaderBody>(find.byType(ReaderBody));
    expect(previewBody.reader.currentReference, previewReference);
    expect(previewBody.reader.flashedReference.value, previewReference);

    await tester.pump(const Duration(milliseconds: 1600));
    expect(previewBody.reader.flashedReference.value, isNull);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('open preview'), findsOneWidget);
    expect(find.byType(ReaderView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ephemeral app bar shows back and keeps the initial reference', (
    tester,
  ) async {
    final reader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
    );
    addTearDown(reader.dispose);

    await tester.pumpWidget(
      _wrap(
        Scaffold(
          appBar: ReaderAppBar.ephemeral(
            reader: reader,
            reference: const Reference(bookId: 1, chapter: 1, verse: 1),
          ),
          body: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Genesis 1:1'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(find.byIcon(Icons.menu), findsNothing);
    expect(find.byIcon(Icons.book_rounded), findsNothing);
    expect(find.byIcon(Icons.tune), findsOneWidget);
    expect(find.byType(GlobalRectReporter), findsNothing);

    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderSettingsBottomSheet), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    reader.navigateTo(const Reference(bookId: 43, chapter: 3, verse: 16));
    await tester.pump();

    expect(find.text('Genesis 1:1'), findsOneWidget);
    expect(find.text('John 3:16'), findsNothing);
  });

  testWidgets('root view owns and disposes its reader and listener', (
    tester,
  ) async {
    final session =
        getIt<ReadingSessionViewModel>() as _FakeReadingSessionViewModel;
    final resourceService = getIt<ResourceService>() as FakeResourceService;

    await tester.pumpWidget(_wrap(const ReaderView.root()));
    await tester.pump();

    expect(resourceService.addListenerCalls, 1);
    expect(resourceService.listenerCount(ResourceType.bible), 1);
    expect(session.navigationTarget, isNotNull);

    final body = tester.widget<ReaderBody>(find.byType(ReaderBody));
    expect(body.reader.session, same(session));
    expect(
      body.reader.currentReference,
      const Reference(bookId: 1, chapter: 1, verse: 1),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(resourceService.removeListenerCalls, 1);
    expect(resourceService.listenerCount(ResourceType.bible), 0);
    expect(session.navigationTarget, isNull);
    expect(session.disposed, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'root app bar keeps the drawer, chooser, plan guide, and actions',
    (tester) async {
      final reader = ReaderViewModel.ephemeral(
        initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
      );
      addTearDown(reader.dispose);

      await tester.pumpWidget(
        _wrap(
          Scaffold(
            appBar: ReaderAppBar.root(reader: reader),
            body: const SizedBox.shrink(),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ReferenceChooser), findsOneWidget);
      expect(find.byIcon(Icons.menu), findsOneWidget);
      expect(find.byIcon(Icons.book_rounded), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      expect(find.byIcon(Icons.splitscreen), findsNothing);
      expect(find.byIcon(Icons.tune), findsOneWidget);
      expect(find.byTooltip('Reader Settings'), findsOneWidget);
      expect(find.byType(GlobalRectReporter), findsOneWidget);
    },
  );

  testWidgets('parallel Bible switch shows and hides the panel in the reader', (
    tester,
  ) async {
    final readerSettings = getIt<ReaderSettingsViewModel>();
    final reader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
    );
    addTearDown(reader.dispose);

    await tester.pumpWidget(
      _wrap(
        Scaffold(
          appBar: ReaderAppBar.ephemeral(
            reader: reader,
            reference: const Reference(bookId: 1, chapter: 1, verse: 1),
          ),
          body: ReaderBody(reader: reader, settings: readerSettings),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(BiblePanel), findsNothing);

    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(find.text('Parallel Bible'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(readerSettings.parallelBibleEnabled, isTrue);
    expect(reader.isSinglePanel, isFalse);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(BiblePanel), findsOneWidget);

    await tester.tap(find.byIcon(Icons.tune));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(readerSettings.parallelBibleEnabled, isFalse);
    expect(reader.isSinglePanel, isTrue);
    expect(find.byType(BiblePanel), findsNothing);
  });

  testWidgets('root app bar badge follows outdated resource counts', (
    tester,
  ) async {
    final reader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
    );
    addTearDown(reader.dispose);

    await tester.pumpWidget(
      _wrap(
        Scaffold(
          appBar: ReaderAppBar.root(reader: reader),
          body: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pump();

    final badgeFinder = find.byType(Badge);
    expect(tester.widget<Badge>(badgeFinder).isLabelVisible, isFalse);

    resourceQueryService.setOutdatedCounts(
      const OutdatedResourceCounts(total: 1, byType: {ResourceType.bible: 1}),
    );
    await tester.pump();

    expect(tester.widget<Badge>(badgeFinder).isLabelVisible, isTrue);
    expect(resourceQueryService.outdatedWatchRequests, 1);
  });

  testWidgets('root app bar settings button opens the reader settings sheet', (
    tester,
  ) async {
    final reader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
    );
    addTearDown(reader.dispose);

    await tester.pumpWidget(
      _wrap(
        Scaffold(
          appBar: ReaderAppBar.root(reader: reader),
          body: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();

    expect(find.byType(ReaderSettingsBottomSheet), findsOneWidget);
  });
}
