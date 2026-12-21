import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/audio/audio_service.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/reader_app_bar.dart';
import 'package:gbt/reader/ui/reader_body.dart';
import 'package:gbt/reader/ui/reader_view.dart';
import 'package:gbt/reading_plan/ui/book_completed_overlay.dart';
import 'package:gbt/reading_plan/ui/goal_reached_overlay.dart';
import 'package:gbt/reading_plan/ui/reading_session_hud.dart';
import 'package:gbt/services/app_guide/global_rect.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/home/appbar/reference_chooser/reference_chooser.dart';
import 'package:gbt/ui/home/home_manager.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:material_ui/material_ui.dart';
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

class _FakeResourceService extends Fake implements ResourceService {
  @override
  final ValueNotifier<OutdatedResourceCounts> outdatedResourceCounts =
      ValueNotifier(const OutdatedResourceCounts());
}

class _FakeHomeManager extends Fake implements HomeManager {
  @override
  final chooserKey = GlobalKey<ReferenceChooserState>();

  @override
  void setInputMode(ReferenceInputMode mode) {}

  @override
  void setEnabledDigits(Set<int> digits) {}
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

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();

    final userSettings = UserSettings();
    await userSettings.init();
    getIt.registerSingleton<UserSettings>(userSettings);
    getIt.registerSingleton<BibleNavigation>(createTestBibleNavigation());
    getIt.registerSingleton<AudioService>(FakeAudioService());
    getIt.registerSingleton<HebrewGreekDatabase>(_FakeHebrewGreekDatabase());
    getIt.registerSingleton<MessengerViewModel>(FakeMessengerViewModel());
    getIt.registerSingleton<ResourceService>(_FakeResourceService());
    getIt.registerSingleton<HomeManager>(_FakeHomeManager());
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
    expect(find.byIcon(Icons.splitscreen), findsOneWidget);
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
    expect(find.byType(GlobalRectReporter), findsNothing);

    reader.navigateTo(const Reference(bookId: 43, chapter: 3, verse: 16));
    await tester.pump();

    expect(find.text('Genesis 1:1'), findsOneWidget);
    expect(find.text('John 3:16'), findsNothing);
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
      expect(find.byIcon(Icons.splitscreen), findsOneWidget);
      expect(find.byType(GlobalRectReporter), findsOneWidget);
    },
  );
}
