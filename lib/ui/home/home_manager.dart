import 'package:material_ui/material_ui.dart';
import 'package:gbt/app_state.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/l10n/app_languages.dart';
import 'package:gbt/services/app_guide/app_guide_manager.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';

class HomeManager {
  final _bibleService = getIt<BibleService>();
  final _settings = getIt<UserSettings>();
  final readingSessionViewModel = getIt<ReadingSessionViewModel>();
  final appGuideManager = getIt<AppGuideManager>();
  final _appState = getIt<AppState>();

  late final ReaderViewModel reader;

  HomeManager() {
    reader = ReaderViewModel.root(
      settings: _settings,
      session: readingSessionViewModel,
    );
    _bibleService.addBibleResourceChangeListener(_onBibleResourceChanged);
  }

  Future<void> _onBibleResourceChanged(String bibleId) async {
    if (reader.currentBible != bibleId) return;

    if (!await _bibleService.bibleExists(bibleId)) {
      final previous = _settings.currentBible;
      await _settings.clearCurrentBible();
      if (_settings.currentBible != previous) return;
    }

    reader.reloadChaptersForBible(bibleId);
  }

  int get currentBookId => reader.currentReference?.bookId ?? 1;
  int get currentChapter => reader.currentReference?.chapter ?? 1;

  Future<void> checkOnboarding(BuildContext context) async {
    if (_settings.hasSetLocale) return;

    final systemLocale = View.of(context).platformDispatcher.locale;
    final isSupported = AppLanguages.supported.any(
      (l) => l.code == systemLocale.languageCode,
    );

    await _settings.setLocale(isSupported ? systemLocale.languageCode : 'en');

    _appState.init();
  }

  void closeBiblePanel() {
    reader.closeBiblePanel();
  }

  void togglePanelState() {
    reader.togglePanelState();
  }

  /// Navigates the reader to [reference] and persists the chapter.
  void jumpToReference(Reference reference) {
    reader.navigateTo(reference);
  }

  void dispose() {
    _bibleService.removeBibleResourceChangeListener(_onBibleResourceChanged);

    reader.dispose();
  }
}
