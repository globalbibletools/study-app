import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SettingsRepository> createTestSettingsRepository({
  String? legacyDailyGoal,
}) async {
  SharedPreferences.setMockInitialValues({'rsDailyGoal': ?legacyDailyGoal});
  final settings = SettingsRepository();
  await settings.init();
  return settings;
}
