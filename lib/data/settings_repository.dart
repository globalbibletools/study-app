import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/common/reference.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import 'setting.dart';
import 'settings_migrations.dart';

enum VerseLayout { paragraph, versePerLine }

class SettingsRepository {
  late SharedPreferences _prefs;
  final _queue = SerialQueue();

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
  static const _verseLayoutKey = 'verseLayout';
  static const _hasSeenReadingCheckboxGuideKey = '_hasSeenReadingCheckboxGuide';
  static const _hasSeenReadingSessionGuideKey = '_hasSeenReadingSessionGuide';
  static const _occurrenceParallelBiblesKey = 'occurrenceParallelBibles';
  static const _legacyDailyGoalKey = 'rsDailyGoal';
  static const _lastSeenChangelogVersionKey = 'lastSeenChangelogVersion';

  static const double minFontScale = 0.8;
  static const double maxFontScale = 1.5;
  static const double fontScaleStep = 0.1;
  static const int fontScaleDivisions = 7;
  static const double baseFontSize = 20.0;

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

  late final Setting<ThemeMode> _themeMode;
  late final Setting<Reference> _currentReference;
  late final Setting<double> _hebrewFontScale;
  late final Setting<double> _greekFontScale;
  late final Setting<double> _bibleFontScale;
  late final Setting<double> _wordDetailsFontScale;
  late final Setting<Locale?> _locale;
  late final Setting<String> _glossLang;
  late final Setting<bool> _isHebrewSearch;
  late final Setting<bool> _shouldUseSystemKeyboard;
  late final Setting<String> _currentBible;
  late final Setting<String?> _downloadLang;
  late final Setting<VerseLayout> _verseLayout;
  late final Setting<bool> _hasSeenReadingCheckboxGuide;
  late final Setting<bool> _hasSeenReadingSessionGuide;
  late final Setting<String?> _legacyDailyGoal;
  late final Setting<String?> _lastSeenChangelogVersion;
  late final Setting<List<String>> _occurrenceParallelBibles;

  bool _clearCurrentBible = false;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    await migrateSettings(_prefs);

    _themeMode = Setting(
      _readThemeMode(),
      persist: _persistThemeMode,
      queue: _queue,
    );
    _currentReference = Setting(
      _readCurrentReference(),
      persist: _persistCurrentReference,
      queue: _queue,
      normalize: _normalizeReference,
    );
    _hebrewFontScale = _fontScaleSetting(_hebrewFontScaleKey);
    _greekFontScale = _fontScaleSetting(_greekFontScaleKey);
    _bibleFontScale = _fontScaleSetting(_bibleFontScaleKey);
    _wordDetailsFontScale = _fontScaleSetting(_wordDetailsFontScaleKey);
    _locale = Setting(
      _readLocale(),
      persist: _persistLocale,
      queue: _queue,
      normalize: (locale) =>
          locale == null ? null : Locale(locale.languageCode),
    );
    _glossLang = Setting(
      _prefs.getString(_glossLangKey) ?? 'eng',
      persist: (value) => _prefs.setString(_glossLangKey, value),
      queue: _queue,
    );
    _isHebrewSearch = Setting(
      _prefs.getBool(_isHebrewSearchKey) ?? true,
      persist: (value) => _prefs.setBool(_isHebrewSearchKey, value),
      queue: _queue,
    );
    _shouldUseSystemKeyboard = Setting(
      _prefs.getBool(_useSystemKeyboardKey) ?? false,
      persist: (value) => _prefs.setBool(_useSystemKeyboardKey, value),
      queue: _queue,
    );
    _currentBible = Setting(
      _prefs.getString(currentBibleKey) ?? defaultCurrentBible,
      persist: _persistCurrentBible,
      queue: _queue,
    );
    _downloadLang = Setting(
      _prefs.getString(_downloadLangKey),
      persist: (value) => _persistNullableString(_downloadLangKey, value),
      queue: _queue,
    );
    _verseLayout = Setting(
      VerseLayout.values[_prefs.getInt(_verseLayoutKey) ?? 0],
      persist: (value) => _prefs.setInt(_verseLayoutKey, value.index),
      queue: _queue,
    );
    _hasSeenReadingCheckboxGuide = Setting(
      _prefs.getBool(_hasSeenReadingCheckboxGuideKey) ?? false,
      persist: (value) =>
          _prefs.setBool(_hasSeenReadingCheckboxGuideKey, value),
      queue: _queue,
    );
    _hasSeenReadingSessionGuide = Setting(
      _prefs.getBool(_hasSeenReadingSessionGuideKey) ?? false,
      persist: (value) => _prefs.setBool(_hasSeenReadingSessionGuideKey, value),
      queue: _queue,
    );
    _legacyDailyGoal = Setting(
      _prefs.getString(_legacyDailyGoalKey),
      persist: (value) => _persistNullableString(_legacyDailyGoalKey, value),
      queue: _queue,
    );
    _lastSeenChangelogVersion = Setting(
      _prefs.getString(_lastSeenChangelogVersionKey),
      persist: (value) =>
          _persistNullableString(_lastSeenChangelogVersionKey, value),
      queue: _queue,
    );
    _occurrenceParallelBibles = Setting(
      _prefs.getStringList(_occurrenceParallelBiblesKey) ?? const [],
      persist: (value) =>
          _prefs.setStringList(_occurrenceParallelBiblesKey, value),
      queue: _queue,
      normalize: (value) => List<String>.unmodifiable(value),
      equals: listEquals,
    );
  }

  Setting<double> _fontScaleSetting(String key) {
    final value = _prefs.get(key);
    return Setting(
      value is double ? value : 1.0,
      persist: (value) => _prefs.setDouble(key, value),
      queue: _queue,
      normalize: normalizeFontScale,
    );
  }

  ThemeMode _readThemeMode() {
    return switch (_prefs.getString(_themeModeKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> _persistThemeMode(ThemeMode value) {
    return switch (value) {
      ThemeMode.light => _prefs.setString(_themeModeKey, 'light'),
      ThemeMode.dark => _prefs.setString(_themeModeKey, 'dark'),
      ThemeMode.system => _prefs.remove(_themeModeKey),
    };
  }

  Reference _readCurrentReference() {
    return Reference(
      bookId: _prefs.getInt(_currentBookIdKey) ?? 1,
      chapter: _prefs.getInt(_currentChapterKey) ?? 1,
      verse: _prefs.getInt(_currentVerseKey) ?? 1,
    );
  }

  static Reference _normalizeReference(Reference ref) {
    return Reference(
      bookId: ref.bookId,
      chapter: ref.chapter,
      verse: ref.verse,
    );
  }

  Future<void> _persistCurrentReference(Reference ref) async {
    await _prefs.setInt(_currentBookIdKey, ref.bookId);
    await _prefs.setInt(_currentChapterKey, ref.chapter);
    await _prefs.setInt(_currentVerseKey, ref.verse);
  }

  Locale? _readLocale() {
    final code = _prefs.getString(_localeKey);
    return code == null ? null : Locale(code);
  }

  Future<void> _persistLocale(Locale? locale) {
    if (locale == null) return _prefs.remove(_localeKey);
    return _prefs.setString(_localeKey, locale.languageCode);
  }

  Future<void> _persistCurrentBible(String value) {
    if (_clearCurrentBible) return _prefs.remove(currentBibleKey);
    return _prefs.setString(currentBibleKey, value);
  }

  Future<bool> _persistNullableString(String key, String? value) {
    if (value == null) return _prefs.remove(key);
    return _prefs.setString(key, value);
  }

  ThemeMode get themeMode => _themeMode.value;
  ValueListenable<ThemeMode> get themeModeListenable => _themeMode;
  Future<void> setThemeMode(ThemeMode value) => _themeMode.set(value);

  Reference get currentReference => _currentReference.value;
  ValueListenable<Reference> get currentReferenceListenable =>
      _currentReference;
  Future<void> setCurrentReference(Reference ref) => _currentReference.set(ref);

  double get hebrewFontScale => _hebrewFontScale.value;
  ValueListenable<double> get hebrewFontScaleListenable => _hebrewFontScale;
  Future<void> setHebrewFontScale(double scale) => _hebrewFontScale.set(scale);

  double get greekFontScale => _greekFontScale.value;
  ValueListenable<double> get greekFontScaleListenable => _greekFontScale;
  Future<void> setGreekFontScale(double scale) => _greekFontScale.set(scale);

  double get bibleFontScale => _bibleFontScale.value;
  ValueListenable<double> get bibleFontScaleListenable => _bibleFontScale;
  Future<void> setBibleFontScale(double scale) => _bibleFontScale.set(scale);

  double get wordDetailsFontScale => _wordDetailsFontScale.value;
  ValueListenable<double> get wordDetailsFontScaleListenable =>
      _wordDetailsFontScale;
  Future<void> setWordDetailsFontScale(double scale) =>
      _wordDetailsFontScale.set(scale);

  Locale? get locale => _locale.value;
  ValueListenable<Locale?> get localeListenable => _locale;
  Future<void> setLocale(Locale? locale) => _locale.set(locale);

  String get glossLang => _glossLang.value;
  ValueListenable<String> get glossLangListenable => _glossLang;
  Future<void> setGlossLang(String code) => _glossLang.set(code);

  bool get isHebrewSearch => _isHebrewSearch.value;
  ValueListenable<bool> get isHebrewSearchListenable => _isHebrewSearch;
  Future<void> setIsHebrewSearch(bool value) => _isHebrewSearch.set(value);

  bool get shouldUseSystemKeyboard => _shouldUseSystemKeyboard.value;
  ValueListenable<bool> get shouldUseSystemKeyboardListenable =>
      _shouldUseSystemKeyboard;
  Future<void> setUseSystemKeyboard(bool value) =>
      _shouldUseSystemKeyboard.set(value);

  String get currentBible => _currentBible.value;
  ValueListenable<String> get currentBibleListenable => _currentBible;
  Future<void> setCurrentBible(String bibleId) {
    _clearCurrentBible = false;
    return _currentBible.set(bibleId);
  }

  Future<void> clearCurrentBible() {
    _clearCurrentBible = true;
    return _currentBible.set(defaultCurrentBible);
  }

  String? get downloadLang => _downloadLang.value;
  ValueListenable<String?> get downloadLangListenable => _downloadLang;
  Future<void> setDownloadLang(String? code) => _downloadLang.set(code);

  VerseLayout get verseLayout => _verseLayout.value;
  ValueListenable<VerseLayout> get verseLayoutListenable => _verseLayout;
  Future<void> setVerseLayout(VerseLayout value) => _verseLayout.set(value);

  bool get hasSeenReadingCheckboxGuide => _hasSeenReadingCheckboxGuide.value;
  ValueListenable<bool> get hasSeenReadingCheckboxGuideListenable =>
      _hasSeenReadingCheckboxGuide;
  Future<void> setHasSeenReadingCheckboxGuide(bool value) =>
      _hasSeenReadingCheckboxGuide.set(value);

  bool get hasSeenReadingSessionGuide => _hasSeenReadingSessionGuide.value;
  ValueListenable<bool> get hasSeenReadingSessionGuideListenable =>
      _hasSeenReadingSessionGuide;
  Future<void> setHasSeenReadingSessionGuide(bool value) =>
      _hasSeenReadingSessionGuide.set(value);

  String? get legacyDailyGoal => _legacyDailyGoal.value;
  ValueListenable<String?> get legacyDailyGoalListenable => _legacyDailyGoal;
  Future<void> setLegacyDailyGoal(String? value) => _legacyDailyGoal.set(value);
  Future<void> clearLegacyDailyGoal() => _legacyDailyGoal.set(null);

  String? get lastSeenChangelogVersion => _lastSeenChangelogVersion.value;
  ValueListenable<String?> get lastSeenChangelogVersionListenable =>
      _lastSeenChangelogVersion;
  Future<void> setLastSeenChangelogVersion(String value) =>
      _lastSeenChangelogVersion.set(value);

  List<String> get occurrenceParallelBibles => _occurrenceParallelBibles.value;
  ValueListenable<List<String>> get occurrenceParallelBiblesListenable =>
      _occurrenceParallelBibles;
  Future<void> setOccurrenceParallelBibles(List<String> bibles) =>
      _occurrenceParallelBibles.set(bibles);
}
