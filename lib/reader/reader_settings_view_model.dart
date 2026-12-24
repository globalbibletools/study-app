import 'dart:async';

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

  late final StreamSubscription<SettingsChange> _changesSubscription;

  ReaderSettingsViewModel() {
    _changesSubscription = _settings.changes.listen((_) {
      refreshFromSettings();
    });
  }

  static bool isHebrew(int bookId) => bookId <= 39;

  void handleZoomForBook(int bookId, double newScale) {
    final scale = UserSettings.normalizeFontScale(newScale);
    if (isHebrew(bookId)) {
      _hebrewFontScaleNotifier.value = scale;
      _settings.setHebrewFontScale(scale);
    } else {
      _greekFontScaleNotifier.value = scale;
      _settings.setGreekFontScale(scale);
    }
  }

  Future<void> saveFontScale(double scale) async {
    final normalized = UserSettings.normalizeFontScale(scale);
    _bibleFontScaleNotifier.value = normalized;
    await _settings.setBibleFontScale(normalized);
  }

  void refreshFromSettings() {
    _hebrewFontScaleNotifier.value = _settings.hebrewFontScale;
    _greekFontScaleNotifier.value = _settings.greekFontScale;
    _bibleFontScaleNotifier.value = _settings.bibleFontScale;
    _verseLayoutNotifier.value = _settings.verseLayout;
  }

  void dispose() {
    _changesSubscription.cancel();
    _hebrewFontScaleNotifier.dispose();
    _greekFontScaleNotifier.dispose();
    _bibleFontScaleNotifier.dispose();
    _verseLayoutNotifier.dispose();
  }
}
