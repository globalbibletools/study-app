import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/features/audio_player/bottom_audio_player.dart';
import 'package:gbt/domains/bible_core/audio_query_service.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/word.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/bible_panel/bible_panel.dart';
import 'package:gbt/reader/ui/reader_body.dart';
import 'package:gbt/features/reading_session/components/book_completed_overlay.dart';
import 'package:gbt/features/reading_session/components/goal_reached_overlay.dart';
import 'package:gbt/features/reading_session/components/reading_session_hud.dart';
import 'package:gbt/domains/bible_core/bible_query_service.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/domains/bible_core/original_text_query_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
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

class _TrackingReader extends ReaderViewModel {
  _TrackingReader()
    : super.ephemeral(
        initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
      );

  int coveredCount = 0;

  @override
  Future<void> onCovered() async {
    coveredCount++;
  }
}

Widget _wrap(Widget child) {
  return MaterialApp(
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReaderViewModel reader;
  late ReaderSettingsViewModel settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    getIt.registerSingleton<ResourceQueryService>(FakeResourceQueryService());

    final userSettings = SettingsRepository();
    await userSettings.init();
    getIt.registerSingleton<SettingsRepository>(userSettings);
    getIt.registerSingleton<BibleNavigation>(createTestBibleNavigation());
    getIt.registerSingleton<AudioQueryService>(FakeAudioQueryService());
    getIt.registerSingleton<OriginalTextQueryService>(
      _FakeOriginalTextQueryService(),
    );
    getIt.registerSingleton<BibleQueryService>(FakeBibleQueryService());
    getIt.registerSingleton<ResourceService>(FakeResourceService());
    getIt.registerSingleton<MessengerViewModel>(FakeMessengerViewModel());

    settings = ReaderSettingsViewModel();
    getIt.registerSingleton<ReaderSettingsViewModel>(settings);
    reader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
    );
  });

  tearDown(() async {
    reader.dispose();
    await getIt.reset();
  });

  testWidgets('shared setting shows and hides the parallel Bible panel', (
    tester,
  ) async {
    final sharedReader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
    );
    addTearDown(sharedReader.dispose);

    await tester.pumpWidget(
      _wrap(ReaderBody(reader: sharedReader, settings: settings)),
    );
    await tester.pump();

    expect(find.byType(BiblePanel), findsNothing);

    settings.setParallelBibleEnabled(true);
    await tester.pump();

    expect(find.byType(BiblePanel), findsOneWidget);
    expect(sharedReader.isSinglePanel, isFalse);

    settings.setParallelBibleEnabled(false);
    await tester.pump();

    expect(find.byType(BiblePanel), findsNothing);
    expect(sharedReader.isSinglePanel, isTrue);
  });

  testWidgets('bare mount without a session renders no session UI', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(ReaderBody(reader: reader, settings: settings)),
    );
    await tester.pump();

    expect(find.byType(BottomAudioPlayer), findsOneWidget);
    expect(find.byType(ReadingSessionHud), findsNothing);
    expect(find.byType(GoalReachedOverlay), findsNothing);
    expect(find.byType(BookCompletedOverlay), findsNothing);
  });

  testWidgets('RouteAware subscription pauses audio when covered', (
    tester,
  ) async {
    final observer = RouteObserver<Route<dynamic>>();
    final trackingReader = _TrackingReader();
    addTearDown(trackingReader.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: [observer],
        home: Scaffold(
          body: ReaderBody(
            reader: trackingReader,
            settings: settings,
            routeObserver: observer,
          ),
        ),
      ),
    );
    await tester.pump();

    Navigator.of(
      tester.element(find.byType(ReaderBody)),
    ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pump();

    expect(trackingReader.coveredCount, 1);
  });

  testWidgets('RouteAware subscription pauses audio when a dialog covers it', (
    tester,
  ) async {
    final observer = RouteObserver<Route<dynamic>>();
    final trackingReader = _TrackingReader();
    addTearDown(trackingReader.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: [observer],
        home: Scaffold(
          body: ReaderBody(
            reader: trackingReader,
            settings: settings,
            routeObserver: observer,
          ),
        ),
      ),
    );
    await tester.pump();

    final context = tester.element(find.byType(ReaderBody));
    showDialog<void>(
      context: context,
      builder: (_) => const AlertDialog(content: Text('Word details')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Word details'), findsOneWidget);
    expect(trackingReader.coveredCount, 1);
  });
}
