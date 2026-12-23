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

  test('emits on current Bible changes to every listener', () async {
    final first = <String>[];
    final second = <String>[];
    settings.currentBibleChanges.listen(first.add);
    settings.currentBibleChanges.listen(second.add);

    await settings.setCurrentBible('spa_blm');
    await pumpEventQueue();

    expect(first, ['spa_blm']);
    expect(second, ['spa_blm']);
  });

  test('does not emit when the current Bible value is unchanged', () async {
    final events = <String>[];
    settings.currentBibleChanges.listen(events.add);

    await settings.setCurrentBible(UserSettings.defaultCurrentBible);
    await settings.setCurrentBible('spa_blm');
    await settings.setCurrentBible('spa_blm');
    await pumpEventQueue();

    expect(events, ['spa_blm']);
  });

  test('clearing emits the default only when the value changes', () async {
    final events = <String>[];
    settings.currentBibleChanges.listen(events.add);

    await settings.clearCurrentBible();
    await settings.setCurrentBible('spa_blm');
    await settings.clearCurrentBible();
    await settings.clearCurrentBible();
    await pumpEventQueue();

    expect(events, ['spa_blm', UserSettings.defaultCurrentBible]);
    expect(settings.currentBible, UserSettings.defaultCurrentBible);
  });
}
