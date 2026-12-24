import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/audio/audio_player.dart';
import 'package:gbt/audio/audio_service.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/bible_panel/bible_panel.dart';
import 'package:gbt/reader/ui/reader_body.dart';
import 'package:gbt/reading_plan/ui/book_completed_overlay.dart';
import 'package:gbt/reading_plan/ui/goal_reached_overlay.dart';
import 'package:gbt/reading_plan/ui/reading_session_hud.dart';
import 'package:gbt/resources/resource_language.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripture/scripture.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fixtures/bible_navigation_fixture.dart';
import '../../fixtures/fake_audio_service.dart';
import '../../fixtures/fake_messenger_view_model.dart';

class _FakeHebrewGreekDatabase implements HebrewGreekDatabase {
  @override
  Future<List<HebrewGreekWord>> getChapter(int bookId, int chapter) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBibleService extends Fake implements BibleService {
  @override
  ResourceLanguageTextDirection get currentTextDirection =>
      ResourceLanguageTextDirection.ltr;

  @override
  Future<List<UsfmLine>> getChapter(
    int bookId,
    int chapter, {
    required String bibleId,
    bool acquire = true,
  }) async => const [];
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

    final userSettings = UserSettings();
    await userSettings.init();
    getIt.registerSingleton<UserSettings>(userSettings);
    getIt.registerSingleton<BibleNavigation>(createTestBibleNavigation());
    getIt.registerSingleton<AudioService>(FakeAudioService());
    getIt.registerSingleton<HebrewGreekDatabase>(_FakeHebrewGreekDatabase());
    getIt.registerSingleton<BibleService>(_FakeBibleService());
    getIt.registerSingleton<MessengerViewModel>(FakeMessengerViewModel());

    settings = ReaderSettingsViewModel();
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
    final shared = ReaderSettingsViewModel();
    addTearDown(shared.dispose);
    final sharedReader = ReaderViewModel.ephemeral(
      initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
      readerSettings: shared,
    );
    addTearDown(sharedReader.dispose);

    await tester.pumpWidget(
      _wrap(ReaderBody(reader: sharedReader, settings: shared)),
    );
    await tester.pump();

    expect(find.byType(BiblePanel), findsNothing);

    shared.setParallelBibleEnabled(true);
    await tester.pump();

    expect(find.byType(BiblePanel), findsOneWidget);
    expect(sharedReader.isSinglePanel, isFalse);

    shared.setParallelBibleEnabled(false);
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
