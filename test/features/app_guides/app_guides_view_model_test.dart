import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/features/app_guides/app_guides_view_model.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeReadingSessionViewModel implements ReadingSessionViewModel {
  @override
  bool hasActiveSession = false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsRepository settings;
  late FakeReadingSessionViewModel session;
  late AppGuidesViewModel guides;

  Future<void> setUpGuides([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(values);
    await getIt.reset();

    settings = SettingsRepository();
    await settings.init();
    session = FakeReadingSessionViewModel();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<ReadingSessionViewModel>(session);
    guides = AppGuidesViewModel();
  }

  tearDown(() async {
    guides.dispose();
    await getIt.reset();
  });

  test(
    'shows the reading session guide before any session has been seen',
    () async {
      await setUpGuides();

      expect(guides.shouldShowReadingSessionGuide, isTrue);
      expect(guides.shouldShowReadingCheckboxGuide, isFalse);
      expect(guides.anyGuideShown(), isTrue);
    },
  );

  test('shows the checkbox guide only during an active session after the '
      'session guide has been seen', () async {
    await setUpGuides();
    await settings.hasSeenReadingSessionGuide.set(true);
    session.hasActiveSession = true;

    expect(guides.shouldShowReadingSessionGuide, isFalse);
    expect(guides.shouldShowReadingCheckboxGuide, isTrue);
    expect(guides.anyGuideShown(), isTrue);
  });

  test('hides the checkbox guide outside an active session', () async {
    await setUpGuides();
    await settings.hasSeenReadingSessionGuide.set(true);

    expect(guides.shouldShowReadingSessionGuide, isFalse);
    expect(guides.shouldShowReadingCheckboxGuide, isFalse);
    expect(guides.anyGuideShown(), isFalse);
  });

  test('dismissing the session guide updates the notifier and persists the '
      'legacy setting', () async {
    await setUpGuides();

    await guides.dismissReadingSessionGuide();

    expect(guides.readingSessionGuideDismissedNotifier.value, isTrue);
    expect(guides.shouldShowReadingSessionGuide, isFalse);
    expect(guides.anyGuideShown(), isFalse);
    expect(settings.hasSeenReadingSessionGuide.value, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('_hasSeenReadingSessionGuide'), isTrue);
  });

  test('dismissing the checkbox guide updates the notifier and persists the '
      'legacy setting', () async {
    await setUpGuides();
    await settings.hasSeenReadingSessionGuide.set(true);
    session.hasActiveSession = true;

    await guides.dismissReadingCheckboxGuide();

    expect(guides.readingCheckboxGuideDismissedNotifier.value, isTrue);
    expect(guides.shouldShowReadingCheckboxGuide, isFalse);
    expect(guides.anyGuideShown(), isFalse);
    expect(settings.hasSeenReadingCheckboxGuide.value, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('_hasSeenReadingCheckboxGuide'), isTrue);
  });

  test('respects previously persisted guide flags', () async {
    await setUpGuides({
      '_hasSeenReadingSessionGuide': true,
      '_hasSeenReadingCheckboxGuide': true,
    });
    session.hasActiveSession = true;

    expect(guides.shouldShowReadingSessionGuide, isFalse);
    expect(guides.shouldShowReadingCheckboxGuide, isFalse);
    expect(guides.anyGuideShown(), isFalse);
  });
}
