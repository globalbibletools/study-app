import 'dart:async';
import 'dart:ui';

import 'package:gbt/common/reference.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'settings_migrations.dart';

enum VerseLayout { paragraph, versePerLine }

class SettingsChange {
  const SettingsChange(this.key, this.value);

  final String key;
  final Object? value;

  @override
  String toString() => 'SettingsChange($key, $value)';
}

class UserSettings {
  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    await migrateSettings(_prefs);
  }

  static const _themeModeKey = 'themeMode';
  static const _currentChapterKey = 'currentChapter';
  static const _currentBookIdKey = 'currentBookId';
  static const _currentVerseKey = 'currentVerse';
  static const _hebrewFontScaleKey = 'hebrewFontScale';
  static const _greekFontScaleKey = 'greekFontScale';
  static const _bibleFontScaleKey = 'bibleFontScale';
  static const _wordDetailsFontScaleKey = 'wordDetailsFontScale';
  static const _localeKey = 'locale';
  static const _glossLangKey = 'glossLang';
  static const _isHebrewSearchKey = 'isHebrewSearch';
  static const _useSystemKeyboardKey = 'useSystemKeyboard';
  static const currentBibleKey = 'currentBible';
  static const defaultCurrentBible = 'eng_bsb';
  static const _downloadLangKey = 'downloadLang';
  static const _verseLayout = "verseLayout";
  static const _hasSeenReadingCheckboxGuideKey = '_hasSeenReadingCheckboxGuide';
  static const _hasSeenReadingSessionGuideKey = '_hasSeenReadingSessionGuide';
  static const _occurrenceParallelBiblesKey = 'occurrenceParallelBibles';
  static const _legacyDailyGoalKey = 'rsDailyGoal';
  static const _lastSeenChangelogVersionKey = 'lastSeenChangelogVersion';

  final _changes = StreamController<SettingsChange>.broadcast();

  Stream<SettingsChange> get changes => _changes.stream;

  Future<void> _update<T>(
    String key,
    T Function() read,
    Future<void> Function() write,
  ) async {
    final previous = read();
    await write();
    final next = read();
    if (!_sameValue(previous, next)) {
      _changes.add(SettingsChange(key, next));
    }
  }

  static bool _sameValue(Object? a, Object? b) {
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i]) return false;
      }
      return true;
    }
    return a == b;
  }

  String? get themeMode {
    return _prefs.getString(_themeModeKey);
  }

  Future<void> setThemeMode(String? value) {
    return _update(_themeModeKey, () => themeMode, () async {
      if (value == null) {
        await _prefs.remove(_themeModeKey);
        return;
      }
      await _prefs.setString(_themeModeKey, value);
    });
  }

  bool get hasSetLocale => _prefs.containsKey(_localeKey);

  Reference get currentReference {
    final bookId = _prefs.getInt(_currentBookIdKey) ?? 1;
    final chapter = _prefs.getInt(_currentChapterKey) ?? 1;
    final verse = _prefs.getInt(_currentVerseKey) ?? 1;
    return Reference(bookId: bookId, chapter: chapter, verse: verse);
  }

  Future<void> setCurrentReference(Reference ref) {
    return _update(_currentChapterKey, () => currentReference, () async {
      await _prefs.setInt(_currentBookIdKey, ref.bookId);
      await _prefs.setInt(_currentChapterKey, ref.chapter);
      await _prefs.setInt(_currentVerseKey, ref.verse);
    });
  }

  double get baseFontSize => 20.0;

  static const double minFontScale = 0.8;
  static const double maxFontScale = 1.5;
  static const double fontScaleStep = 0.1;
  static const int fontScaleDivisions = 7;

  static double normalizeFontScale(
    double value, {
    double min = minFontScale,
    double max = maxFontScale,
  }) {
    if (!value.isFinite) return 1.0.clamp(min, max).toDouble();
    final clamped = value.clamp(min, max);
    final steps = ((clamped - min) / fontScaleStep).round();
    final snapped = min + steps * fontScaleStep;
    return double.parse(snapped.clamp(min, max).toStringAsFixed(2));
  }

  double _readFontScale(String key) {
    final value = _prefs.get(key);
    if (value is! double) return 1.0;
    return normalizeFontScale(value);
  }

  Future<void> _writeFontScale(String key, double scale) {
    return _prefs.setDouble(key, normalizeFontScale(scale));
  }

  double get hebrewFontScale => _readFontScale(_hebrewFontScaleKey);

  Future<void> setHebrewFontScale(double scale) {
    return _update(
      _hebrewFontScaleKey,
      () => hebrewFontScale,
      () => _writeFontScale(_hebrewFontScaleKey, scale),
    );
  }

  double get greekFontScale => _readFontScale(_greekFontScaleKey);

  Future<void> setGreekFontScale(double scale) {
    return _update(
      _greekFontScaleKey,
      () => greekFontScale,
      () => _writeFontScale(_greekFontScaleKey, scale),
    );
  }

  double get bibleFontScale => _readFontScale(_bibleFontScaleKey);

  Future<void> setBibleFontScale(double scale) {
    return _update(
      _bibleFontScaleKey,
      () => bibleFontScale,
      () => _writeFontScale(_bibleFontScaleKey, scale),
    );
  }

  double get wordDetailsFontScale => _readFontScale(_wordDetailsFontScaleKey);

  Future<void> setWordDetailsFontScale(double scale) {
    return _update(
      _wordDetailsFontScaleKey,
      () => wordDetailsFontScale,
      () => _writeFontScale(_wordDetailsFontScaleKey, scale),
    );
  }

  Locale get locale {
    final localeCode = _prefs.getString(_localeKey) ?? 'en';
    return Locale(localeCode);
  }

  Future<void> setLocale(String? localeCode) {
    return _update(_localeKey, () => _prefs.getString(_localeKey), () async {
      if (localeCode == null) {
        await _prefs.remove(_localeKey);
      } else {
        await _prefs.setString(_localeKey, localeCode);
      }
    });
  }

  String get glossLang {
    return _prefs.getString(_glossLangKey) ?? 'eng';
  }

  Future<void> setGlossLang(String code) {
    return _update(
      _glossLangKey,
      () => glossLang,
      () => _prefs.setString(_glossLangKey, code),
    );
  }

  bool get isHebrewSearch {
    return _prefs.getBool(_isHebrewSearchKey) ?? true;
  }

  Future<void> setIsHebrewSearch(bool value) {
    return _update(
      _isHebrewSearchKey,
      () => isHebrewSearch,
      () => _prefs.setBool(_isHebrewSearchKey, value),
    );
  }

  bool get shouldUseSystemKeyboard {
    return _prefs.getBool(_useSystemKeyboardKey) ?? false;
  }

  Future<void> setUseSystemKeyboard(bool value) {
    return _update(
      _useSystemKeyboardKey,
      () => shouldUseSystemKeyboard,
      () => _prefs.setBool(_useSystemKeyboardKey, value),
    );
  }

  String get currentBible {
    return _prefs.getString(currentBibleKey) ?? defaultCurrentBible;
  }

  Future<void> setCurrentBible(String bibleId) {
    return _update(
      currentBibleKey,
      () => currentBible,
      () => _prefs.setString(currentBibleKey, bibleId),
    );
  }

  Future<void> clearCurrentBible() {
    return _update(
      currentBibleKey,
      () => currentBible,
      () => _prefs.remove(currentBibleKey),
    );
  }

  String? get downloadLang {
    return _prefs.getString(_downloadLangKey);
  }

  Future<void> setDownloadLang(String? code) {
    return _update(_downloadLangKey, () => downloadLang, () async {
      if (code == null) {
        await _prefs.remove(_downloadLangKey);
      } else {
        await _prefs.setString(_downloadLangKey, code);
      }
    });
  }

  VerseLayout get verseLayout {
    return VerseLayout.values[_prefs.getInt(_verseLayout) ?? 0];
  }

  Future<void> setVerseLayout(VerseLayout value) {
    return _update(
      _verseLayout,
      () => verseLayout,
      () => _prefs.setInt(_verseLayout, value.index),
    );
  }

  bool get hasSeenReadingCheckboxGuide {
    return _prefs.getBool(_hasSeenReadingCheckboxGuideKey) ?? false;
  }

  Future<void> setHasSeenReadingCheckboxGuide(bool value) {
    return _update(
      _hasSeenReadingCheckboxGuideKey,
      () => hasSeenReadingCheckboxGuide,
      () => _prefs.setBool(_hasSeenReadingCheckboxGuideKey, value),
    );
  }

  bool get hasSeenReadingSessionGuide {
    return _prefs.getBool(_hasSeenReadingSessionGuideKey) ?? false;
  }

  Future<void> setHasSeenReadingSessionGuide(bool value) {
    return _update(
      _hasSeenReadingSessionGuideKey,
      () => hasSeenReadingSessionGuide,
      () => _prefs.setBool(_hasSeenReadingSessionGuideKey, value),
    );
  }

  /// The daily goal stored by the pre-reading-plan reading session settings.
  /// Format: `<minutes|verses>-<value>`, for example `verses-15`.
  String? get legacyDailyGoal {
    return _prefs.getString(_legacyDailyGoalKey);
  }

  Future<void> clearLegacyDailyGoal() {
    return _update(
      _legacyDailyGoalKey,
      () => legacyDailyGoal,
      () => _prefs.remove(_legacyDailyGoalKey),
    );
  }

  String? get lastSeenChangelogVersion {
    return _prefs.getString(_lastSeenChangelogVersionKey);
  }

  Future<void> setLastSeenChangelogVersion(String value) {
    return _update(
      _lastSeenChangelogVersionKey,
      () => lastSeenChangelogVersion,
      () => _prefs.setString(_lastSeenChangelogVersionKey, value),
    );
  }

  List<String> get occurrenceParallelBibles {
    return _prefs.getStringList(_occurrenceParallelBiblesKey) ?? const [];
  }

  Future<void> setOccurrenceParallelBibles(List<String> bibles) {
    return _update(
      _occurrenceParallelBiblesKey,
      () => occurrenceParallelBibles,
      () => _prefs.setStringList(_occurrenceParallelBiblesKey, bibles),
    );
  }
}
