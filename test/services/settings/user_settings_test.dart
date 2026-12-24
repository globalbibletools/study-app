import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late UserSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = UserSettings();
    await settings.init();
  });

  test('emits current Bible changes to every listener', () async {
    final first = <SettingsChange>[];
    final second = <SettingsChange>[];
    settings.changes.listen(first.add);
    settings.changes.listen(second.add);

    await settings.setCurrentBible('spa_blm');
    await pumpEventQueue();

    expect(first, hasLength(1));
    expect(first.single.key, UserSettings.currentBibleKey);
    expect(first.single.value, 'spa_blm');
    expect(second.single.value, 'spa_blm');
  });

  test('does not emit when the current Bible value is unchanged', () async {
    final events = <SettingsChange>[];
    settings.changes.listen(events.add);

    await settings.setCurrentBible(UserSettings.defaultCurrentBible);
    await settings.setCurrentBible('spa_blm');
    await settings.setCurrentBible('spa_blm');
    await pumpEventQueue();

    expect(events, hasLength(1));
    expect(events.single.value, 'spa_blm');
  });

  test('clearing emits the default only when the value changes', () async {
    final events = <SettingsChange>[];
    settings.changes.listen(events.add);

    await settings.clearCurrentBible();
    await settings.setCurrentBible('spa_blm');
    await settings.clearCurrentBible();
    await settings.clearCurrentBible();
    await pumpEventQueue();

    expect(events.map((event) => event.value), [
      'spa_blm',
      UserSettings.defaultCurrentBible,
    ]);
    expect(settings.currentBible, UserSettings.defaultCurrentBible);
  });

  test('emits key and value for other settings when they change', () async {
    final events = <SettingsChange>[];
    settings.changes.listen(events.add);

    await settings.setHebrewFontScale(1.5);
    await settings.setHebrewFontScale(1.5);
    await settings.setVerseLayout(VerseLayout.versePerLine);
    await pumpEventQueue();

    expect(events.map((event) => event.key), [
      'hebrewFontScale',
      'verseLayout',
    ]);
    expect(events.first.value, 1.5);
    expect(events.last.value, VerseLayout.versePerLine);
  });

  test('missing font scales default to 1.0', () {
    expect(settings.hebrewFontScale, 1.0);
    expect(settings.greekFontScale, 1.0);
    expect(settings.bibleFontScale, 1.0);
    expect(settings.wordDetailsFontScale, 1.0);
  });

  test('invalid font scale values fall back to 1.0', () async {
    SharedPreferences.setMockInitialValues({
      'hebrewFontScale': '1.5',
      'greekFontScale': 2,
      'bibleFontScale': double.nan,
      'wordDetailsFontScale': double.infinity,
    });
    final invalid = UserSettings();
    await invalid.init();

    expect(invalid.hebrewFontScale, 1.0);
    expect(invalid.greekFontScale, 1.0);
    expect(invalid.bibleFontScale, 1.0);
    expect(invalid.wordDetailsFontScale, 1.0);
  });

  test('font scale reads clamp and snap to the 0.1 grid', () async {
    SharedPreferences.setMockInitialValues({
      'hebrewFontScale': 1.08,
      'greekFontScale': 0.2,
      'bibleFontScale': 3.0,
      'wordDetailsFontScale': 1.34,
    });
    final stored = UserSettings();
    await stored.init();

    expect(stored.hebrewFontScale, 1.1);
    expect(stored.greekFontScale, 0.8);
    expect(stored.bibleFontScale, 1.5);
    expect(stored.wordDetailsFontScale, 1.3);
  });

  test('font scale writes persist the clamped and snapped value', () async {
    final events = <SettingsChange>[];
    settings.changes.listen(events.add);

    await settings.setHebrewFontScale(1.08);
    await settings.setGreekFontScale(0.1);
    await settings.setBibleFontScale(3.0);
    await settings.setWordDetailsFontScale(1.36);
    await pumpEventQueue();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('hebrewFontScale'), 1.1);
    expect(prefs.getDouble('greekFontScale'), 0.8);
    expect(prefs.getDouble('bibleFontScale'), 1.5);
    expect(prefs.getDouble('wordDetailsFontScale'), 1.4);
    expect(events.map((event) => event.value), [1.1, 0.8, 1.5, 1.4]);
  });

  test('equivalent font scale writes emit nothing', () async {
    final events = <SettingsChange>[];
    settings.changes.listen(events.add);

    await settings.setHebrewFontScale(1.44);
    await settings.setHebrewFontScale(1.4);
    await settings.setHebrewFontScale(1.42);
    await pumpEventQueue();

    expect(events, hasLength(1));
    expect(events.single.value, 1.4);
  });

  test('non-finite font scale writes fall back to 1.0', () async {
    final events = <SettingsChange>[];
    settings.changes.listen(events.add);

    await settings.setHebrewFontScale(double.nan);
    await pumpEventQueue();

    expect(settings.hebrewFontScale, 1.0);
    expect(events, isEmpty);
  });
}
