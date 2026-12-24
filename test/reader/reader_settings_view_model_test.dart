import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late UserSettings settings;
  late ReaderSettingsViewModel viewModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    settings = UserSettings();
    await settings.init();
    getIt.registerSingleton<UserSettings>(settings);
    viewModel = ReaderSettingsViewModel();
  });

  tearDown(() async {
    viewModel.dispose();
    await getIt.reset();
  });

  test('routes zoom to Hebrew and Greek scales by book id', () async {
    viewModel.handleZoomForBook(1, 1.5);
    viewModel.handleZoomForBook(40, 2.0);

    expect(viewModel.hebrewFontScale.value, 1.5);
    expect(viewModel.greekFontScale.value, 2.0);
    expect(settings.hebrewFontScale, 1.5);
    expect(settings.greekFontScale, 2.0);
    expect(ReaderSettingsViewModel.isHebrew(39), isTrue);
    expect(ReaderSettingsViewModel.isHebrew(40), isFalse);
  });

  test('zoom and saves clamp and snap to the 0.25 grid', () async {
    viewModel.handleZoomForBook(1, 1.6);
    viewModel.handleZoomForBook(40, 0.2);
    await viewModel.saveFontScale(1.37);

    expect(viewModel.hebrewFontScale.value, 1.5);
    expect(viewModel.greekFontScale.value, 0.5);
    expect(viewModel.bibleFontScale.value, 1.25);
    expect(settings.hebrewFontScale, 1.5);
    expect(settings.greekFontScale, 0.5);
    expect(settings.bibleFontScale, 1.25);
  });

  test('saves and refreshes all persisted reader settings', () async {
    await viewModel.saveFontScale(1.25);
    expect(viewModel.bibleFontScale.value, 1.25);
    expect(settings.bibleFontScale, 1.25);

    await settings.setHebrewFontScale(1.75);
    await settings.setGreekFontScale(1.6);
    await settings.setBibleFontScale(1.4);
    await settings.setVerseLayout(VerseLayout.versePerLine);

    viewModel.refreshFromSettings();

    expect(viewModel.hebrewFontScale.value, 1.75);
    expect(viewModel.greekFontScale.value, 1.5);
    expect(viewModel.bibleFontScale.value, 1.5);
    expect(viewModel.verseLayout.value, VerseLayout.versePerLine);
    expect(viewModel.baseFontSize, settings.baseFontSize);
  });

  test('subscribes to settings changes made outside the reader', () async {
    await settings.setHebrewFontScale(0.75);
    await settings.setGreekFontScale(1.25);
    await settings.setBibleFontScale(1.75);
    await settings.setVerseLayout(VerseLayout.versePerLine);
    await pumpEventQueue();

    expect(viewModel.hebrewFontScale.value, 0.75);
    expect(viewModel.greekFontScale.value, 1.25);
    expect(viewModel.bibleFontScale.value, 1.75);
    expect(viewModel.verseLayout.value, VerseLayout.versePerLine);
  });
}
