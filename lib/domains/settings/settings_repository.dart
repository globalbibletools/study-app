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

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    await migrateSettings(_prefs);
  }

  Setting<T> _setting<T>(
    T initial, {
    required SettingPersist<T> persist,
    T? defaultValue,
    T Function(T)? normalize,
    bool Function(T, T)? equals,
  }) {
    return Setting(
      initial,
      persist: persist,
      defaultValue: defaultValue,
      normalize: normalize,
      equals: equals,
      queue: _queue,
    );
  }

  Future<bool> _persistString(String key, String? value) =>
      value == null ? _prefs.remove(key) : _prefs.setString(key, value);

  Future<bool> _persistInt(String key, int? value) =>
      value == null ? _prefs.remove(key) : _prefs.setInt(key, value);

  Future<bool> _persistBool(String key, bool? value) =>
      value == null ? _prefs.remove(key) : _prefs.setBool(key, value);

  Future<bool> _persistStringList(String key, List<String>? value) =>
      value == null ? _prefs.remove(key) : _prefs.setStringList(key, value);

  late final themeMode = _setting(
    switch (_prefs.getString(_themeModeKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    },
    defaultValue: ThemeMode.system,
    persist: (value) async {
      if (value == null || value == ThemeMode.system) {
        await _prefs.remove(_themeModeKey);
      } else {
        await _prefs.setString(
          _themeModeKey,
          value == ThemeMode.light ? 'light' : 'dark',
        );
      }
    },
  );

  late final currentReference = _setting(
    Reference(
      bookId: _prefs.getInt(_currentBookIdKey) ?? 1,
      chapter: _prefs.getInt(_currentChapterKey) ?? 1,
      verse: _prefs.getInt(_currentVerseKey) ?? 1,
    ),
    defaultValue: const Reference(bookId: 1, chapter: 1, verse: 1),
    persist: (ref) async {
      if (ref == null) {
        await _prefs.remove(_currentBookIdKey);
        await _prefs.remove(_currentChapterKey);
        await _prefs.remove(_currentVerseKey);
        return;
      }
      await _prefs.setInt(_currentBookIdKey, ref.bookId);
      await _prefs.setInt(_currentChapterKey, ref.chapter);
      await _prefs.setInt(_currentVerseKey, ref.verse);
    },
    normalize: (ref) =>
        Reference(bookId: ref.bookId, chapter: ref.chapter, verse: ref.verse),
  );

  late final hebrewFontScale = _fontScaleSetting(_hebrewFontScaleKey);
  late final greekFontScale = _fontScaleSetting(_greekFontScaleKey);
  late final bibleFontScale = _fontScaleSetting(_bibleFontScaleKey);
  late final wordDetailsFontScale = _fontScaleSetting(_wordDetailsFontScaleKey);

  Setting<double> _fontScaleSetting(String key) {
    final value = _prefs.get(key);
    return _setting(
      value is double ? value : 1.0,
      defaultValue: 1.0,
      persist: (scale) =>
          scale == null ? _prefs.remove(key) : _prefs.setDouble(key, scale),
      normalize: normalizeFontScale,
    );
  }

  late final locale = _setting<Locale?>(
    switch (_prefs.getString(_localeKey)) {
      null => null,
      final code => Locale(code),
    },
    persist: (locale) => locale == null
        ? _prefs.remove(_localeKey)
        : _prefs.setString(_localeKey, locale.languageCode),
    normalize: (locale) => locale == null ? null : Locale(locale.languageCode),
  );

  late final glossLang = _setting(
    _prefs.getString(_glossLangKey) ?? 'eng',
    defaultValue: 'eng',
    persist: (value) => _persistString(_glossLangKey, value),
  );

  late final isHebrewSearch = _setting(
    _prefs.getBool(_isHebrewSearchKey) ?? true,
    defaultValue: true,
    persist: (value) => _persistBool(_isHebrewSearchKey, value),
  );

  late final shouldUseSystemKeyboard = _setting(
    _prefs.getBool(_useSystemKeyboardKey) ?? false,
    defaultValue: false,
    persist: (value) => _persistBool(_useSystemKeyboardKey, value),
  );

  late final currentBible = _setting(
    _prefs.getString(currentBibleKey) ?? defaultCurrentBible,
    defaultValue: defaultCurrentBible,
    persist: (value) => _persistString(currentBibleKey, value),
  );

  late final downloadLang = _setting<String?>(
    _prefs.getString(_downloadLangKey),
    persist: (value) => _persistString(_downloadLangKey, value),
  );

  late final verseLayout = _setting(
    VerseLayout.values[_prefs.getInt(_verseLayoutKey) ?? 0],
    defaultValue: VerseLayout.paragraph,
    persist: (value) => _persistInt(_verseLayoutKey, value?.index),
  );

  late final hasSeenReadingCheckboxGuide = _setting(
    _prefs.getBool(_hasSeenReadingCheckboxGuideKey) ?? false,
    defaultValue: false,
    persist: (value) => _persistBool(_hasSeenReadingCheckboxGuideKey, value),
  );

  late final hasSeenReadingSessionGuide = _setting(
    _prefs.getBool(_hasSeenReadingSessionGuideKey) ?? false,
    defaultValue: false,
    persist: (value) => _persistBool(_hasSeenReadingSessionGuideKey, value),
  );

  late final legacyDailyGoal = _setting<String?>(
    _prefs.getString(_legacyDailyGoalKey),
    persist: (value) => _persistString(_legacyDailyGoalKey, value),
  );

  late final lastSeenChangelogVersion = _setting<String?>(
    _prefs.getString(_lastSeenChangelogVersionKey),
    persist: (value) => _persistString(_lastSeenChangelogVersionKey, value),
  );

  late final occurrenceParallelBibles = _setting<List<String>>(
    _prefs.getStringList(_occurrenceParallelBiblesKey) ?? const [],
    defaultValue: const [],
    persist: (value) => _persistStringList(_occurrenceParallelBiblesKey, value),
    normalize: List<String>.unmodifiable,
    equals: listEquals,
  );
}
