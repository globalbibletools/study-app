import 'package:flutter/foundation.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';

class ReaderSettingsViewModel {
  final _settings = getIt<UserSettings>();

  late final _hebrewFontScaleNotifier = ValueNotifier<double>(
    _settings.hebrewFontScale,
  );
  ValueListenable<double> get hebrewFontScale => _hebrewFontScaleNotifier;

  late final _greekFontScaleNotifier = ValueNotifier<double>(
    _settings.greekFontScale,
  );
  ValueListenable<double> get greekFontScale => _greekFontScaleNotifier;

  late final _bibleFontScaleNotifier = ValueNotifier<double>(
    _settings.bibleFontScale,
  );
  ValueListenable<double> get bibleFontScale => _bibleFontScaleNotifier;

  late final _verseLayoutNotifier = ValueNotifier<VerseLayout>(
    _settings.verseLayout,
  );
  ValueListenable<VerseLayout> get verseLayout => _verseLayoutNotifier;

  double get baseFontSize => _settings.baseFontSize;

  static bool isHebrew(int bookId) => bookId <= 39;

  void handleZoomForBook(int bookId, double newScale) {
    if (isHebrew(bookId)) {
      _hebrewFontScaleNotifier.value = newScale;
      _settings.setHebrewFontScale(newScale);
    } else {
      _greekFontScaleNotifier.value = newScale;
      _settings.setGreekFontScale(newScale);
    }
  }

  Future<void> saveFontScale(double scale) async {
    _bibleFontScaleNotifier.value = scale;
    await _settings.setBibleFontScale(scale);
  }

  /// Re-reads persisted values from UserSettings into the notifiers.
  /// Call after returning from the settings screen.
  void refreshFromSettings() {
    _hebrewFontScaleNotifier.value = _settings.hebrewFontScale;
    _greekFontScaleNotifier.value = _settings.greekFontScale;
    _bibleFontScaleNotifier.value = _settings.bibleFontScale;
    _verseLayoutNotifier.value = _settings.verseLayout;
  }
}
