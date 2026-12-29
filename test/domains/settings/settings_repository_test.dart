import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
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
    expect(settings.themeMode.value, ThemeMode.system);
    expect(
      settings.currentReference.value,
      const Reference(bookId: 1, chapter: 1, verse: 1),
    );
    expect(settings.hebrewFontScale.value, 1.0);
    expect(settings.greekFontScale.value, 1.0);
    expect(settings.bibleFontScale.value, 1.0);
    expect(settings.wordDetailsFontScale.value, 1.0);
    expect(settings.locale.value, isNull);
    expect(settings.glossLang.value, 'eng');
    expect(settings.isHebrewSearch.value, isTrue);
    expect(settings.shouldUseSystemKeyboard.value, isFalse);
    expect(settings.currentBible.value, SettingsRepository.defaultCurrentBible);
    expect(settings.downloadLang.value, isNull);
    expect(settings.verseLayout.value, VerseLayout.paragraph);
    expect(settings.hasSeenReadingCheckboxGuide.value, isFalse);
    expect(settings.hasSeenReadingSessionGuide.value, isFalse);
    expect(settings.legacyDailyGoal.value, isNull);
    expect(settings.lastSeenChangelogVersion.value, isNull);
    expect(settings.occurrenceParallelBibles.value, isEmpty);
  });

  test('migrations still run during init', () async {
    final migrated = await createSettings({'locale': 'es'});

    expect(migrated.currentBible.value, 'spa_blm');
    expect(migrated.glossLang.value, 'spa');
  });

  test('emits current Bible changes to every listener', () async {
    final first = <String>[];
    final second = <String>[];
    settings.currentBible.addListener(
      () => first.add(settings.currentBible.value),
    );
    settings.currentBible.addListener(
      () => second.add(settings.currentBible.value),
    );

    await settings.currentBible.set('spa_blm');

    expect(first, ['spa_blm']);
    expect(second, ['spa_blm']);
  });

  test('does not notify when the current Bible value is unchanged', () async {
    final values = <String>[];
    settings.currentBible.addListener(
      () => values.add(settings.currentBible.value),
    );

    await settings.currentBible.set(SettingsRepository.defaultCurrentBible);
    await settings.currentBible.set('spa_blm');
    await settings.currentBible.set('spa_blm');

    expect(values, ['spa_blm']);
  });

  test('clearing notifies the default only when the value changes', () async {
    final values = <String>[];
    settings.currentBible.addListener(
      () => values.add(settings.currentBible.value),
    );

    await settings.currentBible.clear();
    await settings.currentBible.set('spa_blm');
    await settings.currentBible.clear();
    await settings.currentBible.clear();

    expect(values, ['spa_blm', SettingsRepository.defaultCurrentBible]);
    expect(settings.currentBible.value, SettingsRepository.defaultCurrentBible);
  });

  test('clearing the current Bible removes the stored key', () async {
    await settings.currentBible.set('spa_blm');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('currentBible'), 'spa_blm');

    await settings.currentBible.clear();

    expect(prefs.containsKey('currentBible'), isFalse);
    expect(settings.currentBible.value, SettingsRepository.defaultCurrentBible);

    await settings.currentBible.set(SettingsRepository.defaultCurrentBible);
    expect(
      prefs.getString('currentBible'),
      SettingsRepository.defaultCurrentBible,
    );
  });

  test('clearing a defaulted setting resets it and removes its key', () async {
    await settings.glossLang.set('spa');
    await settings.isHebrewSearch.set(false);

    await settings.glossLang.clear();
    await settings.isHebrewSearch.clear();

    final prefs = await SharedPreferences.getInstance();
    expect(settings.glossLang.value, 'eng');
    expect(settings.isHebrewSearch.value, isTrue);
    expect(prefs.containsKey('glossLang'), isFalse);
    expect(prefs.containsKey('isHebrewSearch'), isFalse);
  });

  test(
    'clearing currentReference resets it and removes all three keys',
    () async {
      await settings.currentReference.set(
        const Reference(bookId: 19, chapter: 23, verse: 5),
      );

      await settings.currentReference.clear();

      final prefs = await SharedPreferences.getInstance();
      expect(
        settings.currentReference.value,
        const Reference(bookId: 1, chapter: 1, verse: 1),
      );
      expect(prefs.containsKey('currentBookId'), isFalse);
      expect(prefs.containsKey('currentChapter'), isFalse);
      expect(prefs.containsKey('currentVerse'), isFalse);
    },
  );

  test('emits changes for other settings through their listenables', () async {
    final fontScales = <double>[];
    final layouts = <VerseLayout>[];
    settings.hebrewFontScale.addListener(
      () => fontScales.add(settings.hebrewFontScale.value),
    );
    settings.verseLayout.addListener(
      () => layouts.add(settings.verseLayout.value),
    );

    await settings.hebrewFontScale.set(1.5);
    await settings.hebrewFontScale.set(1.5);
    await settings.verseLayout.set(VerseLayout.versePerLine);

    expect(fontScales, [1.5]);
    expect(layouts, [VerseLayout.versePerLine]);
  });

  test('missing font scales default to 1.0', () {
    expect(settings.hebrewFontScale.value, 1.0);
    expect(settings.greekFontScale.value, 1.0);
    expect(settings.bibleFontScale.value, 1.0);
    expect(settings.wordDetailsFontScale.value, 1.0);
  });

  test('invalid font scale values fall back to 1.0', () async {
    final invalid = await createSettings({
      'hebrewFontScale': '1.5',
      'greekFontScale': 2,
      'bibleFontScale': double.nan,
      'wordDetailsFontScale': double.infinity,
    });

    expect(invalid.hebrewFontScale.value, 1.0);
    expect(invalid.greekFontScale.value, 1.0);
    expect(invalid.bibleFontScale.value, 1.0);
    expect(invalid.wordDetailsFontScale.value, 1.0);
  });

  test('font scale reads clamp and snap to the 0.1 grid', () async {
    final stored = await createSettings({
      'hebrewFontScale': 1.08,
      'greekFontScale': 0.2,
      'bibleFontScale': 3.0,
      'wordDetailsFontScale': 1.34,
    });

    expect(stored.hebrewFontScale.value, 1.1);
    expect(stored.greekFontScale.value, 0.8);
    expect(stored.bibleFontScale.value, 1.5);
    expect(stored.wordDetailsFontScale.value, 1.3);
  });

  test('font scale writes persist the clamped and snapped value', () async {
    final values = <double>[];
    settings.hebrewFontScale.addListener(
      () => values.add(settings.hebrewFontScale.value),
    );
    settings.greekFontScale.addListener(
      () => values.add(settings.greekFontScale.value),
    );
    settings.bibleFontScale.addListener(
      () => values.add(settings.bibleFontScale.value),
    );
    settings.wordDetailsFontScale.addListener(
      () => values.add(settings.wordDetailsFontScale.value),
    );

    await settings.hebrewFontScale.set(1.08);
    await settings.greekFontScale.set(0.1);
    await settings.bibleFontScale.set(3.0);
    await settings.wordDetailsFontScale.set(1.36);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('hebrewFontScale'), 1.1);
    expect(prefs.getDouble('greekFontScale'), 0.8);
    expect(prefs.getDouble('bibleFontScale'), 1.5);
    expect(prefs.getDouble('wordDetailsFontScale'), 1.4);
    expect(values, [1.1, 0.8, 1.5, 1.4]);
  });

  test('equivalent font scale writes emit nothing', () async {
    final values = <double>[];
    settings.hebrewFontScale.addListener(
      () => values.add(settings.hebrewFontScale.value),
    );

    await settings.hebrewFontScale.set(1.44);
    await settings.hebrewFontScale.set(1.4);
    await settings.hebrewFontScale.set(1.42);

    expect(values, [1.4]);
  });

  test('non-finite font scale writes fall back to 1.0', () async {
    final values = <double>[];
    settings.hebrewFontScale.addListener(
      () => values.add(settings.hebrewFontScale.value),
    );

    await settings.hebrewFontScale.set(double.nan);

    expect(settings.hebrewFontScale.value, 1.0);
    expect(values, isEmpty);
  });

  test('themeMode round trips and system removes the stored key', () async {
    final prefs = await SharedPreferences.getInstance();
    final values = <ThemeMode>[];
    settings.themeMode.addListener(() => values.add(settings.themeMode.value));

    await settings.themeMode.set(ThemeMode.light);
    expect(prefs.getString('themeMode'), 'light');
    await settings.themeMode.set(ThemeMode.dark);
    expect(prefs.getString('themeMode'), 'dark');
    await settings.themeMode.set(ThemeMode.system);

    expect(prefs.containsKey('themeMode'), isFalse);
    expect(settings.themeMode.value, ThemeMode.system);
    expect(values, [ThemeMode.light, ThemeMode.dark, ThemeMode.system]);

    final reloaded = await createSettings({'themeMode': 'dark'});
    expect(reloaded.themeMode.value, ThemeMode.dark);
  });

  test('locale stores a language code and null removes the key', () async {
    final prefs = await SharedPreferences.getInstance();
    final values = <Locale?>[];
    settings.locale.addListener(() => values.add(settings.locale.value));

    await settings.locale.set(const Locale('es', 'MX'));
    expect(settings.locale.value, const Locale('es'));
    expect(prefs.getString('locale'), 'es');

    await settings.locale.set(null);
    expect(settings.locale.value, isNull);
    expect(prefs.containsKey('locale'), isFalse);
    expect(values, [const Locale('es'), null]);

    final reloaded = await createSettings({'locale': 'fr'});
    expect(reloaded.locale.value, const Locale('fr'));
  });

  test('currentReference writes all keys and normalizes to a verse', () async {
    final prefs = await SharedPreferences.getInstance();
    final references = <Reference>[];
    settings.currentReference.addListener(
      () => references.add(settings.currentReference.value),
    );

    await settings.currentReference.set(
      const Reference(bookId: 19, chapter: 23, verse: 5, endVerse: 7),
    );

    expect(
      settings.currentReference.value,
      const Reference(bookId: 19, chapter: 23, verse: 5),
    );
    expect(settings.currentReference.value.endVerse, isNull);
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
      reloaded.currentReference.value,
      const Reference(bookId: 19, chapter: 23, verse: 5),
    );
  });

  test('rapid reference writes settle on the latest value', () async {
    final first = settings.currentReference.set(
      const Reference(bookId: 1, chapter: 2, verse: 3),
    );
    final second = settings.currentReference.set(
      const Reference(bookId: 4, chapter: 5, verse: 6),
    );

    await Future.wait([first, second]);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('currentBookId'), 4);
    expect(prefs.getInt('currentChapter'), 5);
    expect(prefs.getInt('currentVerse'), 6);
    expect(
      settings.currentReference.value,
      const Reference(bookId: 4, chapter: 5, verse: 6),
    );
  });

  test(
    'occurrenceParallelBibles uses list equality and is unmodifiable',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final values = <List<String>>[];
      settings.occurrenceParallelBibles.addListener(
        () => values.add(settings.occurrenceParallelBibles.value),
      );

      final input = ['eng_ult', 'spa_blm'];
      await settings.occurrenceParallelBibles.set(input);
      input.add('fra_lsg');

      expect(settings.occurrenceParallelBibles.value, ['eng_ult', 'spa_blm']);
      expect(
        () => settings.occurrenceParallelBibles.value.add('x'),
        throwsUnsupportedError,
      );
      expect(prefs.getStringList('occurrenceParallelBibles'), [
        'eng_ult',
        'spa_blm',
      ]);

      await settings.occurrenceParallelBibles.set(['eng_ult', 'spa_blm']);
      await settings.occurrenceParallelBibles.set(['spa_blm', 'eng_ult']);

      expect(values, [
        ['eng_ult', 'spa_blm'],
        ['spa_blm', 'eng_ult'],
      ]);
    },
  );

  test('verseLayout preserves stored indices', () async {
    final prefs = await SharedPreferences.getInstance();
    await settings.verseLayout.set(VerseLayout.versePerLine);
    expect(prefs.getInt('verseLayout'), VerseLayout.versePerLine.index);

    final reloaded = await createSettings({'verseLayout': 1});
    expect(reloaded.verseLayout.value, VerseLayout.versePerLine);
  });

  test('checkbox guide keeps its legacy underscore key', () async {
    final prefs = await SharedPreferences.getInstance();
    await settings.hasSeenReadingCheckboxGuide.set(true);

    expect(prefs.getBool('_hasSeenReadingCheckboxGuide'), isTrue);

    final reloaded = await createSettings({
      '_hasSeenReadingCheckboxGuide': true,
    });
    expect(reloaded.hasSeenReadingCheckboxGuide.value, isTrue);
  });

  test('reading session guide uses its legacy underscore key', () async {
    final prefs = await SharedPreferences.getInstance();
    await settings.hasSeenReadingSessionGuide.set(true);

    expect(prefs.getBool('_hasSeenReadingSessionGuide'), isTrue);
  });

  test('clearing legacy daily goal removes the stored key', () async {
    final withGoal = await createSettings({'rsDailyGoal': 'verses-15'});
    expect(withGoal.legacyDailyGoal.value, 'verses-15');

    await withGoal.legacyDailyGoal.clear();

    expect(withGoal.legacyDailyGoal.value, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('rsDailyGoal'), isFalse);
  });
}
