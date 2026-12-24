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

  String _word = '';
  String get word => _word;

  String _gloss = '';
  String get gloss => _gloss;

  bool _glossIsAi = false;
  bool get glossIsAi => _glossIsAi;

  TextDirection _glossTextDirection = TextDirection.ltr;
  TextDirection get glossTextDirection => _glossTextDirection;

  String _strongsCode = '';
  String get strongsCode => _strongsCode;

  String _grammar = '';
  String get grammar => _grammar;

  bool get isRtl => _strongsCode.startsWith('H');

  List<LexiconMeaning> _lexiconMeanings = const [];
  List<LexiconMeaning> get lexiconMeanings => _lexiconMeanings;

  double get initialFontScale =>
      UserSettings.normalizeFontScale(_settings.wordDetailsFontScale);

  Future<void> _load(String wordId) async {
    final word = await _hebrewGreekDb.getWordForId(wordId);
    if (word == null) {
      if (_disposed) return;
      _reset();
      return;
    }

    final gloss = await _glossService.glossForId(
      wordId: wordId,
      acquire: false,
    );
    final strongsAndGrammar = await _hebrewGreekDb.getStrongsAndGrammar(wordId);
    final strongsCode = strongsAndGrammar?.$1 ?? '';
    final grammar = strongsAndGrammar?.$2 ?? '';
    final meanings = strongsCode.isEmpty
        ? const <LexiconMeaning>[]
        : await _lexiconDb.getMeaningsForStrongs(strongsCode);
    if (_disposed) return;

    _word = word.text;
    _gloss = gloss?.gloss ?? '';
    _glossIsAi = gloss?.isAiGenerated ?? false;
    _glossTextDirection =
        gloss?.textDirection.toTextDirection ?? TextDirection.ltr;
    _strongsCode = strongsCode;
    _grammar = grammar;
    _lexiconMeanings = meanings;
  }

  void _reset() {
    _word = '';
    _gloss = '';
    _glossIsAi = false;
    _glossTextDirection = TextDirection.ltr;
    _strongsCode = '';
    _grammar = '';
    _lexiconMeanings = const [];
  }

  Future<void> saveFontScale(double scale) async {
    final previous = initialFontScale;
    await _settings.setWordDetailsFontScale(
      UserSettings.normalizeFontScale(scale),
    );
    if (_disposed) return;
    if (initialFontScale == previous) return;
    notifyListeners();
  }

  String get formattedGrammar {
    if (_grammar.trim().isEmpty) return '';
    return _grammar.splitMapJoin(
      RegExp(r'[|,]'),
      onMatch: (match) => match[0]!,
      onNonMatch: _expandGrammarPart,
    );
  }

  String _expandGrammarPart(String part) {
    final token = part.trim();
    if (token.isEmpty) return part;

    final leading = part.length - part.trimLeft().length;
    final trailing = part.length - part.trimRight().length;
    final expanded =
        parseSrgntGrammar(token) ?? parseHebrewGrammar(token) ?? token;
    return '${part.substring(0, leading)}$expanded'
        '${part.substring(part.length - trailing)}';
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
