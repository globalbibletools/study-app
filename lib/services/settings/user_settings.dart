import 'dart:async';
import 'dart:ui';

import 'package:gbt/common/reference.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'settings_migrations.dart';

enum VerseLayout { paragraph, versePerLine }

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
  static const _currentBible = 'currentBible';
  static const defaultCurrentBible = 'eng_bsb';
  static const _downloadLangKey = 'downloadLang';
  static const _verseLayout = "verseLayout";
  static const _hasSeenReadingCheckboxGuideKey = '_hasSeenReadingCheckboxGuide';
  static const _hasSeenReadingSessionGuideKey = '_hasSeenReadingSessionGuide';
  static const _occurrenceParallelBiblesKey = 'occurrenceParallelBibles';
  static const _legacyDailyGoalKey = 'rsDailyGoal';
  static const _lastSeenChangelogVersionKey = 'lastSeenChangelogVersion';

  String? get themeMode {
    return _prefs.getString(_themeModeKey);
  }

  Future<void> setThemeMode(String? value) async {
    if (value == null) {
      await _prefs.remove(_themeModeKey);
      return;
    }
    await _prefs.setString(_themeModeKey, value);
  }

  bool get hasSetLocale => _prefs.containsKey(_localeKey);

  Reference get currentReference {
    final bookId = _prefs.getInt(_currentBookIdKey) ?? 1;
    final chapter = _prefs.getInt(_currentChapterKey) ?? 1;
    final verse = _prefs.getInt(_currentVerseKey) ?? 1;
    return Reference(bookId: bookId, chapter: chapter, verse: verse);
  }

  Future<void> setCurrentReference(Reference ref) async {
    await _prefs.setInt(_currentBookIdKey, ref.bookId);
    await _prefs.setInt(_currentChapterKey, ref.chapter);
    await _prefs.setInt(_currentVerseKey, ref.verse);
  }

  double get baseFontSize => 20.0;

  double get hebrewFontScale => _prefs.getDouble(_hebrewFontScaleKey) ?? 1.0;

  Future<void> setHebrewFontScale(double scale) async {
    await _prefs.setDouble(_hebrewFontScaleKey, scale);
  }

  double get greekFontScale => _prefs.getDouble(_greekFontScaleKey) ?? 1.0;

  Future<void> setGreekFontScale(double scale) async {
    await _prefs.setDouble(_greekFontScaleKey, scale);
  }

  double get bibleFontScale => _prefs.getDouble(_bibleFontScaleKey) ?? 1.0;

  Future<void> setBibleFontScale(double scale) async {
    await _prefs.setDouble(_bibleFontScaleKey, scale);
  }

  double get wordDetailsFontScale =>
      _prefs.getDouble(_wordDetailsFontScaleKey) ?? 1.0;

  Future<void> setWordDetailsFontScale(double scale) async {
    await _prefs.setDouble(_wordDetailsFontScaleKey, scale);
  }

  Locale get locale {
    final localeCode = _prefs.getString(_localeKey) ?? 'en';
    return Locale(localeCode);
  }

  Future<void> setLocale(String? localeCode) async {
    if (localeCode == null) {
      await _prefs.remove(_localeKey);
    } else {
      await _prefs.setString(_localeKey, localeCode);
    }
  }

  String get glossLang {
    return _prefs.getString(_glossLangKey) ?? 'eng';
  }

  Future<void> setGlossLang(String code) async {
    await _prefs.setString(_glossLangKey, code);
  }

  bool get isHebrewSearch {
    return _prefs.getBool(_isHebrewSearchKey) ?? true;
  }

  Future<void> setIsHebrewSearch(bool value) async {
    await _prefs.setBool(_isHebrewSearchKey, value);
  }

  bool get shouldUseSystemKeyboard {
    return _prefs.getBool(_useSystemKeyboardKey) ?? false;
  }

  Future<void> setUseSystemKeyboard(bool value) async {
    await _prefs.setBool(_useSystemKeyboardKey, value);
  }

  final _currentBibleChanges = StreamController<String>.broadcast();

  Stream<String> get currentBibleChanges => _currentBibleChanges.stream;

  String get currentBible {
    return _prefs.getString(_currentBible) ?? defaultCurrentBible;
  }

  Future<void> setCurrentBible(String bibleId) async {
    final previous = currentBible;
    await _prefs.setString(_currentBible, bibleId);
    if (bibleId != previous) {
      _currentBibleChanges.add(bibleId);
    }
  }

  Future<void> clearCurrentBible() async {
    final previous = currentBible;
    await _prefs.remove(_currentBible);
    final next = currentBible;
    if (next != previous) {
      _currentBibleChanges.add(next);
    }
  }

  String? get downloadLang {
    return _prefs.getString(_downloadLangKey);
  }

  Future<void> setDownloadLang(String? code) async {
    if (code == null) {
      await _prefs.remove(_downloadLangKey);
    } else {
      await _prefs.setString(_downloadLangKey, code);
    }
  }

  VerseLayout get verseLayout {
    return VerseLayout.values[_prefs.getInt(_verseLayout) ?? 0];
  }

  Future<void> setVerseLayout(VerseLayout value) async {
    await _prefs.setInt(_verseLayout, value.index);
  }

  bool get hasSeenReadingCheckboxGuide {
    return _prefs.getBool(_hasSeenReadingCheckboxGuideKey) ?? false;
  }

  Future<void> setHasSeenReadingCheckboxGuide(bool value) async {
    await _prefs.setBool(_hasSeenReadingCheckboxGuideKey, value);
  }

  bool get hasSeenReadingSessionGuide {
    return _prefs.getBool(_hasSeenReadingSessionGuideKey) ?? false;
  }

  Future<void> setHasSeenReadingSessionGuide(bool value) async {
    await _prefs.setBool(_hasSeenReadingSessionGuideKey, value);
  }

  /// The daily goal stored by the pre-reading-plan reading session settings.
  /// Format: `<minutes|verses>-<value>`, for example `verses-15`.
  String? get legacyDailyGoal {
    return _prefs.getString(_legacyDailyGoalKey);
  }

  Future<void> clearLegacyDailyGoal() async {
    await _prefs.remove(_legacyDailyGoalKey);
  }

  String? get lastSeenChangelogVersion {
    return _prefs.getString(_lastSeenChangelogVersionKey);
  }

  Future<void> setLastSeenChangelogVersion(String value) async {
    await _prefs.setString(_lastSeenChangelogVersionKey, value);
  }

  List<String> get occurrenceParallelBibles {
    return _prefs.getStringList(_occurrenceParallelBiblesKey) ?? const [];
  }

  Future<void> setOccurrenceParallelBibles(List<String> bibles) async {
    await _prefs.setStringList(_occurrenceParallelBiblesKey, bibles);
  }
}
