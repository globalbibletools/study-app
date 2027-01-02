import 'package:material_ui/material_ui.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';

class AppGuidesViewModel {
  final _settings = getIt<SettingsRepository>();
  final _sessionViewModel = getIt<ReadingSessionViewModel>();

  final checkBoxSpotlightRect = ValueNotifier<Rect?>(null);
  final readingSessionButtonSpotlightRect = ValueNotifier<Rect?>(null);
  final readingCheckboxGuideDismissedNotifier = ValueNotifier<bool>(false);
  final readingSessionGuideDismissedNotifier = ValueNotifier<bool>(false);

  bool get shouldShowReadingSessionGuide {
    return !_sessionViewModel.hasActiveSession &&
        !_settings.hasSeenReadingSessionGuide.value &&
        !readingSessionGuideDismissedNotifier.value;
  }

  bool get shouldShowReadingCheckboxGuide {
    return _sessionViewModel.hasActiveSession &&
        _settings.hasSeenReadingSessionGuide.value &&
        !_settings.hasSeenReadingCheckboxGuide.value &&
        !readingCheckboxGuideDismissedNotifier.value;
  }

  Future<void> dismissReadingCheckboxGuide() async {
    if (readingCheckboxGuideDismissedNotifier.value) return;
    readingCheckboxGuideDismissedNotifier.value = true;
    await _settings.hasSeenReadingCheckboxGuide.set(true);
  }

  Future<void> dismissReadingSessionGuide() async {
    if (readingSessionGuideDismissedNotifier.value) return;
    readingSessionGuideDismissedNotifier.value = true;
    await _settings.hasSeenReadingSessionGuide.set(true);
  }

  bool anyGuideShown() {
    return shouldShowReadingSessionGuide || shouldShowReadingCheckboxGuide;
  }

  void dispose() {
    readingCheckboxGuideDismissedNotifier.dispose();
    readingSessionGuideDismissedNotifier.dispose();
  }
}
