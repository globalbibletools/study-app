import 'dart:ui' show TextDirection;

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/services/gloss/gloss_database.dart';
import 'package:gbt/services/gloss/gloss_service.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/lexicon/database.dart';
import 'package:gbt/services/resources/resource_language.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/word_details/word_study_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late UserSettings settings;
  late FakeWordStudyHebrewGreekDatabase hebrewGreekDatabase;
  late FakeGlossService glossService;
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

    settings = UserSettings();
    await settings.init();
    hebrewGreekDatabase = FakeWordStudyHebrewGreekDatabase()
      ..word = word
      ..strongsAndGrammar = ('H1732', 'Np-ms');
    glossService = FakeGlossService()
      ..gloss = const GlossResult(
        gloss: 'David',
        isAiGenerated: true,
        textDirection: ResourceLanguageTextDirection.ltr,
      );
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

    getIt.registerSingleton<UserSettings>(settings);
    getIt.registerSingleton<HebrewGreekDatabase>(hebrewGreekDatabase);
    getIt.registerSingleton<GlossService>(glossService);
    getIt.registerSingleton<LexiconsDatabase>(lexiconsDatabase);
  });

  tearDown(() async {
    await getIt.reset();
  });

  test('create loads details, gloss, and lexicon meanings', () async {
    final viewModel = await WordStudyViewModel.create('w-ruth');
    addTearDown(viewModel.dispose);

    expect(viewModel.wordDetails.word, 'דָּוִד');
    expect(viewModel.wordDetails.gloss, 'David');
    expect(viewModel.wordDetails.glossIsAi, isTrue);
    expect(viewModel.wordDetails.glossTextDirection, TextDirection.ltr);
    expect(viewModel.wordDetails.strongsCode, 'H1732');
    expect(viewModel.wordDetails.grammar, 'Np-ms');
    expect(viewModel.wordDetails.isRtl, isTrue);
    expect(viewModel.lexiconMeanings, hasLength(1));
    expect(viewModel.lexiconMeanings.single.lemma, 'דָּוִד');
    expect(lexiconsDatabase.requestedStrongs, 'H1732');
  });

  test('create handles a missing word with empty default details', () async {
    hebrewGreekDatabase
      ..word = null
      ..strongsAndGrammar = ('H1732', 'Np-ms');

    final viewModel = await WordStudyViewModel.create('missing');
    addTearDown(viewModel.dispose);

    expect(viewModel.wordDetails.word, isEmpty);
    expect(viewModel.wordDetails.gloss, isEmpty);
    expect(viewModel.wordDetails.glossIsAi, isFalse);
    expect(viewModel.wordDetails.glossTextDirection, TextDirection.ltr);
    expect(viewModel.wordDetails.strongsCode, isEmpty);
    expect(viewModel.wordDetails.grammar, isEmpty);
    expect(viewModel.wordDetails.isRtl, isFalse);
    expect(viewModel.lexiconMeanings, isEmpty);
    expect(lexiconsDatabase.requestedStrongs, isNull);
  });

  test(
    'create keeps the sheet loadable when lexicon meanings are empty',
    () async {
      lexiconsDatabase.meanings = [];

      final viewModel = await WordStudyViewModel.create('w-ruth');
      addTearDown(viewModel.dispose);

      expect(viewModel.wordDetails.word, 'דָּוִד');
      expect(viewModel.wordDetails.grammar, 'Np-ms');
      expect(viewModel.lexiconMeanings, isEmpty);
    },
  );

  test('create handles a word without a Strongs code', () async {
    hebrewGreekDatabase.strongsAndGrammar = null;

    final viewModel = await WordStudyViewModel.create('w-ruth');
    addTearDown(viewModel.dispose);

    expect(viewModel.wordDetails.word, 'דָּוִד');
    expect(viewModel.wordDetails.strongsCode, isEmpty);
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
    SharedPreferences.setMockInitialValues({'wordDetailsFontScale': 1.25});
    settings = UserSettings();
    await settings.init();
    getIt.unregister<UserSettings>();
    getIt.registerSingleton<UserSettings>(settings);

    final viewModel = await WordStudyViewModel.create('w-ruth');
    addTearDown(viewModel.dispose);

    expect(viewModel.initialFontScale, 1.25);
    var notifications = 0;
    viewModel.addListener(() => notifications++);

    await viewModel.saveFontScale(1.75);

    expect(viewModel.initialFontScale, 1.75);
    expect(settings.wordDetailsFontScale, 1.75);
    expect(notifications, 1);
  });

  test('saveFontScale after dispose does not notify', () async {
    final viewModel = await WordStudyViewModel.create('w-ruth');
    var notifications = 0;
    viewModel.addListener(() => notifications++);

    viewModel.dispose();
    await viewModel.saveFontScale(1.5);

    expect(settings.wordDetailsFontScale, 1.5);
    expect(notifications, 0);
  });

  test('expandGrammar expands Hebrew and Greek grammar codes', () async {
    final viewModel = await WordStudyViewModel.create('w-ruth');
    addTearDown(viewModel.dispose);

    expect(viewModel.expandGrammar('N-csc'), contains('noun'));
    expect(
      viewModel.expandGrammar('N....NFS'),
      'noun: nominative feminine singular',
    );
  });
}
