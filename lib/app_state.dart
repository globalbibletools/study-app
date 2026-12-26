import 'package:material_ui/material_ui.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';

class AppState extends ChangeNotifier {
  final _settings = getIt<SettingsRepository>();

  void init() {
    _locale = _settings.locale;
    _themeMode = _settings.themeMode;
    notifyListeners();
  }

  Locale? get locale => _locale;
  Locale? _locale;

  set locale(Locale? locale) {
    if (locale == _locale) return;
    _locale = locale;
    notifyListeners();
  }

  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  void updateThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    _settings.setThemeMode(mode);
    notifyListeners();
  }
}
