import 'dart:ui' show TextDirection;

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/word_study/data_access/lexicon_database.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/word_study/word_study_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_gloss_repository.dart';
import '../fixtures/fake_resource_service.dart';
import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsRepository settings;
  late FakeWordStudyHebrewGreekDatabase hebrewGreekDatabase;
  late FakeGlossRepository glossRepository;
  late FakeResourceService resourceService;
  late FakeLexiconsDatabase lexiconsDatabase;

  final word = HebrewGreekWord(
    id: 'w-ruth',
    reference: const Reference(bookId: 8, chapter: 4, verse: 17),
    text: 'דָּוִד',
    strongsCode: 'H1732',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();

    settings = SettingsRepository();
    await settings.init();
    hebrewGreekDatabase = FakeWordStudyHebrewGreekDatabase()
      ..word = word
      ..strongsAndGrammar = ('H1732', 'Np-ms');
    glossRepository = FakeGlossRepository()
      ..gloss = const Gloss(text: 'David', isAiGenerated: true);
    resourceService = FakeResourceService();
    lexiconsDatabase = FakeLexiconsDatabase()
      ..meanings = [
        LexiconMeaning(
          lexId: 1000,
          grammar: 'proper noun',
          lemma: 'דָּוִד',
          definitionShort: 'David',
          comments: 'A king of Israel',
          glosses: 'David',
        ),
      ];

    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<HebrewGreekDatabase>(hebrewGreekDatabase);
    getIt.registerSingleton<GlossRepository>(glossRepository);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<LexiconsDatabase>(lexiconsDatabase);
  });

  tearDown(() async {
    await getIt.reset();
  });

  test('create loads details, gloss, and lexicon meanings', () async {
    final viewModel = await WordStudyViewModel.create('w-ruth');
    addTearDown(viewModel.dispose);

    expect(viewModel.word, 'דָּוִד');
    expect(viewModel.gloss, 'David');
    expect(viewModel.glossIsAi, isTrue);
    expect(viewModel.glossTextDirection, TextDirection.ltr);
    expect(viewModel.strongsCode, 'H1732');
    expect(viewModel.grammar, 'Np-ms');
    expect(viewModel.isRtl, isTrue);
    expect(viewModel.lexiconMeanings, hasLength(1));
    expect(viewModel.lexiconMeanings.single.lemma, 'דָּוִד');
    expect(lexiconsDatabase.requestedStrongs, 'H1732');
  });

  test('create uses the gloss language text direction', () async {
    resourceService.textDirection = ResourceLanguageTextDirection.rtl;

    final viewModel = await WordStudyViewModel.create('w-ruth');
    addTearDown(viewModel.dispose);

    expect(viewModel.gloss, 'David');
    expect(viewModel.glossTextDirection, TextDirection.rtl);
    expect(glossRepository.glossLangCodes, ['eng']);
    expect(resourceService.textDirectionIds, ['eng']);
  });

  test('create treats a missing gloss resource as no gloss', () async {
    glossRepository.missing = true;

    final viewModel = await WordStudyViewModel.create('w-ruth');
    addTearDown(viewModel.dispose);

    expect(viewModel.gloss, isEmpty);
    expect(viewModel.glossIsAi, isFalse);
    expect(viewModel.glossTextDirection, TextDirection.ltr);
    expect(resourceService.textDirectionIds, isEmpty);
  });

  test('create handles a missing word with empty default details', () async {
    hebrewGreekDatabase
      ..word = null
      ..strongsAndGrammar = ('H1732', 'Np-ms');

    final viewModel = await WordStudyViewModel.create('missing');
    addTearDown(viewModel.dispose);

    expect(viewModel.word, isEmpty);
    expect(viewModel.gloss, isEmpty);
    expect(viewModel.glossIsAi, isFalse);
    expect(viewModel.glossTextDirection, TextDirection.ltr);
    expect(viewModel.strongsCode, isEmpty);
    expect(viewModel.grammar, isEmpty);
    expect(viewModel.isRtl, isFalse);
    expect(viewModel.lexiconMeanings, isEmpty);
    expect(lexiconsDatabase.requestedStrongs, isNull);
  });

  test(
    'create keeps the sheet loadable when lexicon meanings are empty',
    () async {
      lexiconsDatabase.meanings = [];

      final viewModel = await WordStudyViewModel.create('w-ruth');
      addTearDown(viewModel.dispose);

      expect(viewModel.word, 'דָּוִד');
      expect(viewModel.grammar, 'Np-ms');
      expect(viewModel.lexiconMeanings, isEmpty);
    },
  );

  test('create handles a word without a Strongs code', () async {
    hebrewGreekDatabase.strongsAndGrammar = null;

    final viewModel = await WordStudyViewModel.create('w-ruth');
    addTearDown(viewModel.dispose);

    expect(viewModel.word, 'דָּוִד');
    expect(viewModel.strongsCode, isEmpty);
    expect(viewModel.lexiconMeanings, isEmpty);
    expect(lexiconsDatabase.requestedStrongs, isNull);
  });

  test('create rethrows loading failures', () async {
    hebrewGreekDatabase.throwOnGetWord = true;

    await expectLater(
      WordStudyViewModel.create('w-ruth'),
      throwsA(isA<StateError>()),
    );
  });

  test('saveFontScale persists scale and notifies listeners', () async {
    SharedPreferences.setMockInitialValues({'wordDetailsFontScale': 1.3});
    settings = SettingsRepository();
    await settings.init();
    getIt.unregister<SettingsRepository>();
    getIt.registerSingleton<SettingsRepository>(settings);

    final viewModel = await WordStudyViewModel.create('w-ruth');
    addTearDown(viewModel.dispose);

    expect(viewModel.initialFontScale, 1.3);
    var notifications = 0;
    viewModel.addListener(() => notifications++);

    await viewModel.saveFontScale(1.5);

    expect(viewModel.initialFontScale, 1.5);
    expect(settings.wordDetailsFontScale.value, 1.5);
    expect(notifications, 1);
  });

  test('saveFontScale after dispose does not notify', () async {
    final viewModel = await WordStudyViewModel.create('w-ruth');
    var notifications = 0;
    viewModel.addListener(() => notifications++);

    viewModel.dispose();
    await viewModel.saveFontScale(1.5);

    expect(settings.wordDetailsFontScale.value, 1.5);
    expect(notifications, 0);
  });

  test('formattedGrammar expands tokens and preserves separators', () async {
    hebrewGreekDatabase.strongsAndGrammar = ('H1732', 'Prep-b, Art | N-ms');

    final viewModel = await WordStudyViewModel.create('w-ruth');
    addTearDown(viewModel.dispose);

    expect(
      viewModel.formattedGrammar,
      'preposition: prefix beth ("in, with, by"), article | '
      'noun: masculine singular',
    );
  });

  test(
    'formattedGrammar expands Greek and falls back for unknown tokens',
    () async {
      hebrewGreekDatabase.strongsAndGrammar = ('G3056', 'N....NFS');

      final greek = await WordStudyViewModel.create('w-ruth');
      addTearDown(greek.dispose);
      expect(greek.formattedGrammar, 'noun: nominative feminine singular');

      hebrewGreekDatabase.strongsAndGrammar = ('H1732', 'Np-ms');
      final unknown = await WordStudyViewModel.create('w-ruth');
      addTearDown(unknown.dispose);
      expect(unknown.formattedGrammar, 'Np-ms');
    },
  );

  test('formattedGrammar hides empty grammar', () async {
    hebrewGreekDatabase.strongsAndGrammar = ('H1732', '   ');

    final viewModel = await WordStudyViewModel.create('w-ruth');
    addTearDown(viewModel.dispose);

    expect(viewModel.formattedGrammar, isEmpty);
  });

  test('initialFontScale clamps and snaps persisted values', () async {
    SharedPreferences.setMockInitialValues({'wordDetailsFontScale': 1.44});
    settings = SettingsRepository();
    await settings.init();
    getIt.unregister<SettingsRepository>();
    getIt.registerSingleton<SettingsRepository>(settings);

    final viewModel = await WordStudyViewModel.create('w-ruth');
    addTearDown(viewModel.dispose);

    expect(viewModel.initialFontScale, 1.4);
  });

  test(
    'saveFontScale snaps values and skips unchanged notifications',
    () async {
      final viewModel = await WordStudyViewModel.create('w-ruth');
      addTearDown(viewModel.dispose);
      var notifications = 0;
      viewModel.addListener(() => notifications++);

      await viewModel.saveFontScale(1.04);
      expect(settings.wordDetailsFontScale.value, 1.0);
      expect(notifications, 0);

      await viewModel.saveFontScale(0.1);
      expect(viewModel.initialFontScale, 0.8);
      expect(settings.wordDetailsFontScale.value, 0.8);
      expect(notifications, 1);

      await viewModel.saveFontScale(3.0);
      expect(viewModel.initialFontScale, 1.5);
      expect(settings.wordDetailsFontScale.value, 1.5);
      expect(notifications, 2);
    },
  );
}
