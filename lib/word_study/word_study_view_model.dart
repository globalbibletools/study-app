import 'package:flutter/foundation.dart';
import 'package:gbt/domains/bible_core/original_text_query_service.dart';
import 'package:gbt/domains/bible_core/hebrew_grammar.dart';
import 'package:gbt/domains/bible_core/srgnt_grammar.dart';
import 'package:gbt/domains/bible_core/lexicon_query_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';

class WordStudyViewModel extends ChangeNotifier {
  final _originalTextQueryService = getIt<OriginalTextQueryService>();
  final _lexiconQueryService = getIt<LexiconQueryService>();
  final _settings = getIt<SettingsRepository>();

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

  String _wordId = '';
  String get wordId => _wordId;

  String _word = '';
  String get word => _word;

  String _strongsCode = '';
  String get strongsCode => _strongsCode;

  String _grammar = '';
  String get grammar => _grammar;

  bool get isRtl => _strongsCode.startsWith('H');

  List<LexiconMeaning> _lexiconMeanings = const [];
  List<LexiconMeaning> get lexiconMeanings => _lexiconMeanings;

  double get initialFontScale => _settings.wordDetailsFontScale.value;

  Future<void> _load(String wordId) async {
    _wordId = wordId;
    final word = await _originalTextQueryService.getWordForId(wordId);
    if (word == null) {
      if (_disposed) return;
      _reset();
      return;
    }

    final strongsAndGrammar = await _originalTextQueryService
        .getStrongsAndGrammar(wordId);
    final strongsCode = strongsAndGrammar?.$1 ?? '';
    final grammar = strongsAndGrammar?.$2 ?? '';
    final meanings = strongsCode.isEmpty
        ? const <LexiconMeaning>[]
        : await _lexiconQueryService.getMeaningsForStrongs(strongsCode);
    if (_disposed) return;

    _word = word.text;
    _strongsCode = strongsCode;
    _grammar = grammar;
    _lexiconMeanings = meanings;
  }

  void _reset() {
    _word = '';
    _strongsCode = '';
    _grammar = '';
    _lexiconMeanings = const [];
  }

  Future<void> saveFontScale(double scale) async {
    final previous = initialFontScale;
    final pending = _settings.wordDetailsFontScale.set(scale);
    final next = initialFontScale;
    if (!_disposed && next != previous) {
      notifyListeners();
    }
    await pending;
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
