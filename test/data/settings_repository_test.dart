import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsRepository settings;

  Future<SettingsRepository> createSettings([
    Map<String, Object> values = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(values);
    final repository = SettingsRepository();
    await repository.init();
    return repository;
  }

  setUp(() async {
    settings = await createSettings();
  });

  test('defaults match the stored settings contract', () {
    expect(settings.themeMode, ThemeMode.system);
    expect(
      settings.currentReference,
      const Reference(bookId: 1, chapter: 1, verse: 1),
    );
    expect(settings.hebrewFontScale, 1.0);
    expect(settings.greekFontScale, 1.0);
    expect(settings.bibleFontScale, 1.0);
    expect(settings.wordDetailsFontScale, 1.0);
    expect(settings.locale, isNull);
    expect(settings.glossLang, 'eng');
    expect(settings.isHebrewSearch, isTrue);
    expect(settings.shouldUseSystemKeyboard, isFalse);
    expect(settings.currentBible, SettingsRepository.defaultCurrentBible);
    expect(settings.downloadLang, isNull);
    expect(settings.verseLayout, VerseLayout.paragraph);
    expect(settings.hasSeenReadingCheckboxGuide, isFalse);
    expect(settings.hasSeenReadingSessionGuide, isFalse);
    expect(settings.legacyDailyGoal, isNull);
    expect(settings.lastSeenChangelogVersion, isNull);
    expect(settings.occurrenceParallelBibles, isEmpty);
  });

  test('migrations still run during init', () async {
    final migrated = await createSettings({'locale': 'es'});

    expect(migrated.currentBible, 'spa_blm');
    expect(migrated.glossLang, 'spa');
  });

  test('emits current Bible changes to every listener', () async {
    final first = <String>[];
    final second = <String>[];
    settings.currentBibleListenable.addListener(
      () => first.add(settings.currentBible),
    );
    settings.currentBibleListenable.addListener(
      () => second.add(settings.currentBible),
    );

    await settings.setCurrentBible('spa_blm');

    expect(first, ['spa_blm']);
    expect(second, ['spa_blm']);
  });

  test('does not notify when the current Bible value is unchanged', () async {
    final values = <String>[];
    settings.currentBibleListenable.addListener(
      () => values.add(settings.currentBible),
    );

    await settings.setCurrentBible(SettingsRepository.defaultCurrentBible);
    await settings.setCurrentBible('spa_blm');
    await settings.setCurrentBible('spa_blm');

    expect(values, ['spa_blm']);
  });

  test('clearing notifies the default only when the value changes', () async {
    final values = <String>[];
    settings.currentBibleListenable.addListener(
      () => values.add(settings.currentBible),
    );

    await settings.clearCurrentBible();
    await settings.setCurrentBible('spa_blm');
    await settings.clearCurrentBible();
    await settings.clearCurrentBible();

    expect(values, ['spa_blm', SettingsRepository.defaultCurrentBible]);
    expect(settings.currentBible, SettingsRepository.defaultCurrentBible);
  });

  test('clearing the current Bible removes the stored key', () async {
    await settings.setCurrentBible('spa_blm');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('currentBible'), 'spa_blm');

    await settings.clearCurrentBible();

    expect(prefs.containsKey('currentBible'), isFalse);
  });

  test('emits changes for other settings through their listenables', () async {
    final fontScales = <double>[];
    final layouts = <VerseLayout>[];
    settings.hebrewFontScaleListenable.addListener(
      () => fontScales.add(settings.hebrewFontScale),
    );
    settings.verseLayoutListenable.addListener(
      () => layouts.add(settings.verseLayout),
    );

    await settings.setHebrewFontScale(1.5);
    await settings.setHebrewFontScale(1.5);
    await settings.setVerseLayout(VerseLayout.versePerLine);

    expect(fontScales, [1.5]);
    expect(layouts, [VerseLayout.versePerLine]);
  });

  test('missing font scales default to 1.0', () {
    expect(settings.hebrewFontScale, 1.0);
    expect(settings.greekFontScale, 1.0);
    expect(settings.bibleFontScale, 1.0);
    expect(settings.wordDetailsFontScale, 1.0);
  });

  test('invalid font scale values fall back to 1.0', () async {
    final invalid = await createSettings({
      'hebrewFontScale': '1.5',
      'greekFontScale': 2,
      'bibleFontScale': double.nan,
      'wordDetailsFontScale': double.infinity,
    });

    expect(invalid.hebrewFontScale, 1.0);
    expect(invalid.greekFontScale, 1.0);
    expect(invalid.bibleFontScale, 1.0);
    expect(invalid.wordDetailsFontScale, 1.0);
  });

  test('font scale reads clamp and snap to the 0.1 grid', () async {
    final stored = await createSettings({
      'hebrewFontScale': 1.08,
      'greekFontScale': 0.2,
      'bibleFontScale': 3.0,
      'wordDetailsFontScale': 1.34,
    });

    expect(stored.hebrewFontScale, 1.1);
    expect(stored.greekFontScale, 0.8);
    expect(stored.bibleFontScale, 1.5);
    expect(stored.wordDetailsFontScale, 1.3);
  });

  test('font scale writes persist the clamped and snapped value', () async {
    final values = <double>[];
    settings.hebrewFontScaleListenable.addListener(
      () => values.add(settings.hebrewFontScale),
    );
    settings.greekFontScaleListenable.addListener(
      () => values.add(settings.greekFontScale),
    );
    settings.bibleFontScaleListenable.addListener(
      () => values.add(settings.bibleFontScale),
    );
    settings.wordDetailsFontScaleListenable.addListener(
      () => values.add(settings.wordDetailsFontScale),
    );

    await settings.setHebrewFontScale(1.08);
    await settings.setGreekFontScale(0.1);
    await settings.setBibleFontScale(3.0);
    await settings.setWordDetailsFontScale(1.36);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('hebrewFontScale'), 1.1);
    expect(prefs.getDouble('greekFontScale'), 0.8);
    expect(prefs.getDouble('bibleFontScale'), 1.5);
    expect(prefs.getDouble('wordDetailsFontScale'), 1.4);
    expect(values, [1.1, 0.8, 1.5, 1.4]);
  });

  test('equivalent font scale writes emit nothing', () async {
    final values = <double>[];
    settings.hebrewFontScaleListenable.addListener(
      () => values.add(settings.hebrewFontScale),
    );

    await settings.setHebrewFontScale(1.44);
    await settings.setHebrewFontScale(1.4);
    await settings.setHebrewFontScale(1.42);

    expect(values, [1.4]);
  });

  test('non-finite font scale writes fall back to 1.0', () async {
    final values = <double>[];
    settings.hebrewFontScaleListenable.addListener(
      () => values.add(settings.hebrewFontScale),
    );

    await settings.setHebrewFontScale(double.nan);

    expect(settings.hebrewFontScale, 1.0);
    expect(values, isEmpty);
  });

  test('themeMode round trips and system removes the stored key', () async {
    final prefs = await SharedPreferences.getInstance();
    final values = <ThemeMode>[];
    settings.themeModeListenable.addListener(
      () => values.add(settings.themeMode),
    );

    await settings.setThemeMode(ThemeMode.light);
    expect(prefs.getString('themeMode'), 'light');
    await settings.setThemeMode(ThemeMode.dark);
    expect(prefs.getString('themeMode'), 'dark');
    await settings.setThemeMode(ThemeMode.system);

    expect(prefs.containsKey('themeMode'), isFalse);
    expect(settings.themeMode, ThemeMode.system);
    expect(values, [ThemeMode.light, ThemeMode.dark, ThemeMode.system]);

    final reloaded = await createSettings({'themeMode': 'dark'});
    expect(reloaded.themeMode, ThemeMode.dark);
  });

  test('locale stores a language code and null removes the key', () async {
    final prefs = await SharedPreferences.getInstance();
    final values = <Locale?>[];
    settings.localeListenable.addListener(() => values.add(settings.locale));

    await settings.setLocale(const Locale('es', 'MX'));
    expect(settings.locale, const Locale('es'));
    expect(prefs.getString('locale'), 'es');

    await settings.setLocale(null);
    expect(settings.locale, isNull);
    expect(prefs.containsKey('locale'), isFalse);
    expect(values, [const Locale('es'), null]);

    final reloaded = await createSettings({'locale': 'fr'});
    expect(reloaded.locale, const Locale('fr'));
  });

  test('currentReference writes all keys and normalizes to a verse', () async {
    final prefs = await SharedPreferences.getInstance();
    final references = <Reference>[];
    settings.currentReferenceListenable.addListener(
      () => references.add(settings.currentReference),
    );

    await settings.setCurrentReference(
      const Reference(bookId: 19, chapter: 23, verse: 5, endVerse: 7),
    );

    expect(
      settings.currentReference,
      const Reference(bookId: 19, chapter: 23, verse: 5),
    );
    expect(settings.currentReference.endVerse, isNull);
    expect(prefs.getInt('currentBookId'), 19);
    expect(prefs.getInt('currentChapter'), 23);
    expect(prefs.getInt('currentVerse'), 5);
    expect(references, [const Reference(bookId: 19, chapter: 23, verse: 5)]);

    final reloaded = await createSettings({
      'currentBookId': 19,
      'currentChapter': 23,
      'currentVerse': 5,
    });
    expect(
      reloaded.currentReference,
      const Reference(bookId: 19, chapter: 23, verse: 5),
    );
  });

  test('rapid reference writes settle on the latest value', () async {
    final first = settings.setCurrentReference(
      const Reference(bookId: 1, chapter: 2, verse: 3),
    );
    final second = settings.setCurrentReference(
      const Reference(bookId: 4, chapter: 5, verse: 6),
    );

    await Future.wait([first, second]);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('currentBookId'), 4);
    expect(prefs.getInt('currentChapter'), 5);
    expect(prefs.getInt('currentVerse'), 6);
    expect(
      settings.currentReference,
      const Reference(bookId: 4, chapter: 5, verse: 6),
    );
  });

  test(
    'occurrenceParallelBibles uses list equality and is unmodifiable',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final values = <List<String>>[];
      settings.occurrenceParallelBiblesListenable.addListener(
        () => values.add(settings.occurrenceParallelBibles),
      );

      final input = ['eng_ult', 'spa_blm'];
      await settings.setOccurrenceParallelBibles(input);
      input.add('fra_lsg');

      expect(settings.occurrenceParallelBibles, ['eng_ult', 'spa_blm']);
      expect(
        () => settings.occurrenceParallelBibles.add('x'),
        throwsUnsupportedError,
      );
      expect(prefs.getStringList('occurrenceParallelBibles'), [
        'eng_ult',
        'spa_blm',
      ]);

      await settings.setOccurrenceParallelBibles(['eng_ult', 'spa_blm']);
      await settings.setOccurrenceParallelBibles(['spa_blm', 'eng_ult']);

      expect(values, [
        ['eng_ult', 'spa_blm'],
        ['spa_blm', 'eng_ult'],
      ]);
    },
  );

  test('verseLayout preserves stored indices', () async {
    final prefs = await SharedPreferences.getInstance();
    await settings.setVerseLayout(VerseLayout.versePerLine);
    expect(prefs.getInt('verseLayout'), VerseLayout.versePerLine.index);

    final reloaded = await createSettings({'verseLayout': 1});
    expect(reloaded.verseLayout, VerseLayout.versePerLine);
  });

  test('checkbox guide keeps its legacy underscore key', () async {
    final prefs = await SharedPreferences.getInstance();
    await settings.setHasSeenReadingCheckboxGuide(true);

    expect(prefs.getBool('_hasSeenReadingCheckboxGuide'), isTrue);

    final reloaded = await createSettings({
      '_hasSeenReadingCheckboxGuide': true,
    });
    expect(reloaded.hasSeenReadingCheckboxGuide, isTrue);
  });

  test('reading session guide uses its legacy underscore key', () async {
    final prefs = await SharedPreferences.getInstance();
    await settings.setHasSeenReadingSessionGuide(true);

    expect(prefs.getBool('_hasSeenReadingSessionGuide'), isTrue);
  });

  test('clearing legacy daily goal removes the stored key', () async {
    final withGoal = await createSettings({'rsDailyGoal': 'verses-15'});
    expect(withGoal.legacyDailyGoal, 'verses-15');

    await withGoal.clearLegacyDailyGoal();

    expect(withGoal.legacyDailyGoal, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('rsDailyGoal'), isFalse);
  });
}
