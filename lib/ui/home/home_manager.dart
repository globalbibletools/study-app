import 'package:material_ui/material_ui.dart';
import 'package:gbt/app_state.dart';
import 'package:gbt/l10n/app_languages.dart';
import 'package:gbt/services/app_guide/app_guide_manager.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';

class HomeManager {
  final _settings = getIt<UserSettings>();
  final readingSessionViewModel = getIt<ReadingSessionViewModel>();
  final appGuideManager = getIt<AppGuideManager>();
  final _appState = getIt<AppState>();

  Future<void> checkOnboarding(BuildContext context) async {
    if (_settings.hasSetLocale) return;

    final systemLocale = View.of(context).platformDispatcher.locale;
    final isSupported = AppLanguages.supported.any(
      (l) => l.code == systemLocale.languageCode,
    );

    await _settings.setLocale(isSupported ? systemLocale.languageCode : 'en');

    _appState.init();
  }

  void dispose() {}
}
