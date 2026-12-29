import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() async {
    await getIt.reset();
  });

  // The full locator cannot be exercised in a unit test because the database
  // and logger factories need platform channels.
  test('the settings singleton initializes through the locator', () async {
    SharedPreferences.setMockInitialValues({
      'currentBookId': 19,
      'currentChapter': 23,
      'currentVerse': 5,
    });

    getIt.registerSingletonAsync<SettingsRepository>(() async {
      final settings = SettingsRepository();
      await settings.init();
      return settings;
    });

    await getIt.allReady();

    expect(
      getIt<SettingsRepository>().currentReference.value,
      const Reference(bookId: 19, chapter: 23, verse: 5),
    );
  });
}
