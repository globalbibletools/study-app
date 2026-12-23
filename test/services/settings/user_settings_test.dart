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
}
