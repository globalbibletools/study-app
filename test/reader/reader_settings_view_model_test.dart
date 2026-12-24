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
    expect(viewModel.greekFontScale.value, 1.5);
    expect(settings.hebrewFontScale, 1.5);
    expect(settings.greekFontScale, 1.5);
    expect(ReaderSettingsViewModel.isHebrew(39), isTrue);
    expect(ReaderSettingsViewModel.isHebrew(40), isFalse);
  });

  test('zoom and saves clamp and snap to the 0.1 grid', () async {
    viewModel.handleZoomForBook(1, 1.44);
    viewModel.handleZoomForBook(40, 0.2);
    await viewModel.saveFontScale(1.36);

    expect(viewModel.hebrewFontScale.value, 1.4);
    expect(viewModel.greekFontScale.value, 0.7);
    expect(viewModel.bibleFontScale.value, 1.4);
    expect(settings.hebrewFontScale, 1.4);
    expect(settings.greekFontScale, 0.7);
    expect(settings.bibleFontScale, 1.4);
  });

  test('saves and refreshes all persisted reader settings', () async {
    await viewModel.saveFontScale(1.3);
    expect(viewModel.bibleFontScale.value, 1.3);
    expect(settings.bibleFontScale, 1.3);

    await settings.setHebrewFontScale(1.75);
    await settings.setGreekFontScale(1.6);
    await settings.setBibleFontScale(1.4);
    await settings.setVerseLayout(VerseLayout.versePerLine);

    viewModel.refreshFromSettings();

    expect(viewModel.hebrewFontScale.value, 1.5);
    expect(viewModel.greekFontScale.value, 1.5);
    expect(viewModel.bibleFontScale.value, 1.4);
    expect(viewModel.verseLayout.value, VerseLayout.versePerLine);
    expect(viewModel.baseFontSize, settings.baseFontSize);
  });

  test('subscribes to settings changes made outside the reader', () async {
    await settings.setHebrewFontScale(0.8);
    await settings.setGreekFontScale(1.1);
    await settings.setBibleFontScale(1.6);
    await settings.setVerseLayout(VerseLayout.versePerLine);
    await pumpEventQueue();

    expect(viewModel.hebrewFontScale.value, 0.8);
    expect(viewModel.greekFontScale.value, 1.1);
    expect(viewModel.bibleFontScale.value, 1.5);
    expect(viewModel.verseLayout.value, VerseLayout.versePerLine);
  });
}
