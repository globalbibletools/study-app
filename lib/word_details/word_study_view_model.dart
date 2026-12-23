import 'dart:ui' show TextDirection;

import 'package:flutter/foundation.dart';
import 'package:gbt/services/gloss/gloss_service.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/hebrew_greek/hebrew_grammar.dart';
import 'package:gbt/services/hebrew_greek/srgnt_grammar.dart';
import 'package:gbt/services/lexicon/database.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/common/resource_language_text_direction.dart';

class WordStudyViewModel extends ChangeNotifier {
  final _hebrewGreekDb = getIt<HebrewGreekDatabase>();
  final _glossService = getIt<GlossService>();
  final _lexiconDb = getIt<LexiconsDatabase>();
  final _settings = getIt<UserSettings>();

  WordStudyViewModel._();

  static Future<WordStudyViewModel> create(String wordId) async {
    final viewModel = WordStudyViewModel._();

    try {
      await viewModel._load(wordId);
    } catch (_) {
      viewModel.dispose();
      rethrow;
    }

    return viewModel;
  }

  WordDetails _wordDetails = const WordDetails.empty();
  WordDetails get wordDetails => _wordDetails;

  List<LexiconMeaning> _lexiconMeanings = const [];
  List<LexiconMeaning> get lexiconMeanings => _lexiconMeanings;

  double get initialFontScale => _settings.wordDetailsFontScale;

  Future<void> _load(String wordId) async {
    final word = await _hebrewGreekDb.getWordForId(wordId);
    if (word == null) {
      if (_disposed) return;
      _wordDetails = const WordDetails.empty();
      _lexiconMeanings = const [];
      return;
    }

    final gloss = await _glossService.glossForId(wordId: wordId);
    final strongsAndGrammar = await _hebrewGreekDb.getStrongsAndGrammar(wordId);
    final strongsCode = strongsAndGrammar?.$1 ?? '';
    final grammar = strongsAndGrammar?.$2 ?? '';
    final meanings = strongsCode.isEmpty
        ? const <LexiconMeaning>[]
        : await _lexiconDb.getMeaningsForStrongs(strongsCode);
    if (_disposed) return;

    _wordDetails = WordDetails(
      word: word.text,
      gloss: gloss?.gloss ?? '',
      glossIsAi: gloss?.isAiGenerated ?? false,
      glossTextDirection:
          gloss?.textDirection.toTextDirection ?? TextDirection.ltr,
      strongsCode: strongsCode,
      grammar: grammar,
    );
    _lexiconMeanings = meanings;
  }

  Future<void> saveFontScale(double scale) async {
    await _settings.setWordDetailsFontScale(scale);
    if (_disposed) return;
    notifyListeners();
  }

  String expandGrammar(String grammar) {
    final code = grammar.trim();
    return parseSrgntGrammar(code) ?? parseHebrewGrammar(code) ?? code;
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class WordDetails {
  const WordDetails({
    required this.word,
    required this.gloss,
    required this.glossIsAi,
    required this.glossTextDirection,
    required this.strongsCode,
    required this.grammar,
  });

  const WordDetails.empty()
    : word = '',
      gloss = '',
      glossIsAi = false,
      glossTextDirection = TextDirection.ltr,
      strongsCode = '',
      grammar = '';

  final String word;
  final String gloss;

  final bool glossIsAi;
  final TextDirection glossTextDirection;

  final String strongsCode;
  final String grammar;

  bool get isRtl => strongsCode.startsWith('H');
}
