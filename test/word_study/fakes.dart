import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/app_guide/app_guide_manager.dart';
import 'package:gbt/domains/resources/download_service.dart';
import 'package:gbt/services/gloss/gloss_database.dart';
import 'package:gbt/services/gloss/gloss_service.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/word_study/data_access/lexicon_database.dart';

class FakeWordStudyHebrewGreekDatabase implements HebrewGreekDatabase {
  HebrewGreekWord? word;
  (String, String)? strongsAndGrammar;
  bool throwOnGetWord = false;
  bool throwOnRoot = false;
  bool throwOnReferences = false;
  bool throwOnExact = false;
  String? root = 'דּוֹד';
  List<Reference> references = const [
    Reference(bookId: 8, chapter: 4, verse: 17),
  ];
  List<Reference> exactReferences = const [
    Reference(bookId: 8, chapter: 4, verse: 17),
  ];
  List<Reference> searchReferences = const [
    Reference(bookId: 8, chapter: 4, verse: 17),
  ];
  List<HebrewGreekWord> verseWords = const [];
  List<String> wordPrefixes = const [];
  List<String>? lastSearchWords;
  String? lastPrefix;
  bool throwOnSearch = false;

  @override
  Future<HebrewGreekWord?> getWordForId(String wordId) async {
    if (throwOnGetWord) throw StateError('database failure');
    return word;
  }

  @override
  Future<(String, String)?> getStrongsAndGrammar(String wordId) async =>
      strongsAndGrammar;

  @override
  Future<String?> strongsCodeRoot(String strongsCode) async {
    if (throwOnRoot) throw StateError('root failure');
    return root;
  }

  List<Reference> _page(List<Reference> all, int offset, int limit) {
    if (offset >= all.length || limit <= 0) return const [];
    final end = offset + limit < all.length ? offset + limit : all.length;
    return all.sublist(offset, end);
  }

  @override
  Future<List<Reference>> allVersesForStrongsCode(String strongsCode) async {
    if (throwOnReferences) throw StateError('references failure');
    return references;
  }

  @override
  Future<int> countVersesForStrongsCode(String strongsCode) async {
    if (throwOnReferences) throw StateError('references failure');
    return references.length;
  }

  @override
  Future<List<Reference>> versesForStrongsCodePage(
    String strongsCode, {
    required int offset,
    required int limit,
  }) async {
    if (throwOnReferences) throw StateError('references failure');
    return _page(references, offset, limit);
  }

  @override
  Future<List<Reference>> searchExactMatchNoPunctuation(String word) async {
    if (throwOnExact) throw StateError('exact failure');
    return exactReferences;
  }

  @override
  Future<int> countSearchExactMatchNoPunctuation(String word) async {
    if (throwOnExact) throw StateError('exact failure');
    return exactReferences.length;
  }

  @override
  Future<List<Reference>> searchExactMatchNoPunctuationPage(
    String word, {
    required int offset,
    required int limit,
  }) async {
    if (throwOnExact) throw StateError('exact failure');
    return _page(exactReferences, offset, limit);
  }

  @override
  Future<List<String>> getWordsStartingWith(String prefix, {int? limit}) async {
    lastPrefix = prefix;
    if (limit != null && limit >= 0 && limit < wordPrefixes.length) {
      return wordPrefixes.sublist(0, limit);
    }
    return wordPrefixes;
  }

  @override
  Future<int> countSearchVersesByNormalizedWords(
    List<String> normalizedWords,
  ) async {
    if (throwOnSearch) throw StateError('search failure');
    lastSearchWords = List.of(normalizedWords);
    return searchReferences.length;
  }

  @override
  Future<List<Reference>> searchVersesByNormalizedWordsPage(
    List<String> normalizedWords, {
    required int offset,
    required int limit,
  }) async {
    if (throwOnSearch) throw StateError('search failure');
    lastSearchWords = List.of(normalizedWords);
    return _page(searchReferences, offset, limit);
  }

  @override
  Future<List<HebrewGreekWord>> getChapter(int bookId, int chapter) async =>
      const [];

  @override
  Future<List<HebrewGreekWord>> wordsForVerse(
    Reference reference, {
    bool includeStrongs = false,
  }) async {
    if (verseWords.isNotEmpty) return verseWords;
    return [
      HebrewGreekWord(
        id: 'w1',
        reference: reference,
        text: 'דָּוִד',
        strongsCode: 'H1732',
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeGlossService implements GlossService {
  GlossResult? gloss;
  bool throwOnGloss = false;

  @override
  Future<GlossResult?> glossForId({
    required String wordId,
    bool acquire = true,
  }) async {
    if (throwOnGloss) throw StateError('gloss failure');
    return gloss;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeLexiconsDatabase implements LexiconsDatabase {
  List<LexiconMeaning> meanings = [];
  bool throwOnMeanings = false;
  String? requestedStrongs;

  @override
  Future<List<LexiconMeaning>> getMeaningsForStrongs(String strongsCode) async {
    if (throwOnMeanings) throw StateError('lexicon failure');
    requestedStrongs = strongsCode;
    return meanings;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeDownloadService implements DownloadService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeReadingSessionViewModel implements ReadingSessionViewModel {
  void Function(Reference)? navigationTarget;
  @override
  void attachNavigationTarget(void Function(Reference)? navigateTo) {
    navigationTarget = navigateTo;
  }

  @override
  void dispose() {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAppGuideManager implements AppGuideManager {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
