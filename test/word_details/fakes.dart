import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/app_guide/app_guide_manager.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/services/download/download.dart';
import 'package:gbt/services/gloss/gloss_database.dart';
import 'package:gbt/services/gloss/gloss_service.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/lexicon/database.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:scripture/scripture.dart';

class FakeWordStudyHebrewGreekDatabase implements HebrewGreekDatabase {
  HebrewGreekWord? word;
  (String, String)? strongsAndGrammar;
  bool throwOnGetWord = false;
  String? root = 'דּוֹד';
  List<Reference> references = const [
    Reference(bookId: 8, chapter: 4, verse: 17),
  ];
  List<Reference> exactReferences = const [
    Reference(bookId: 8, chapter: 4, verse: 17),
  ];
  List<HebrewGreekWord> verseWords = const [];

  @override
  Future<HebrewGreekWord?> getWordForId(String wordId) async {
    if (throwOnGetWord) throw StateError('database failure');
    return word;
  }

  @override
  Future<(String, String)?> getStrongsAndGrammar(String wordId) async =>
      strongsAndGrammar;

  @override
  Future<String?> strongsCodeRoot(String strongsCode) async => root;

  @override
  Future<List<Reference>> allVersesForStrongsCode(String strongsCode) async =>
      references;

  @override
  Future<List<Reference>> searchExactMatchNoPunctuation(String word) async =>
      exactReferences;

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
    void Function(String)? onDatabaseMissing,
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

class FakeResourceService implements ResourceService {
  @override
  Future<bool> resourceExists(ResourceType type, String id) async => false;

  @override
  Future<String> getResourceLocalPath(ResourceType type, String id) async =>
      '/mock/$id.db';

  @override
  Future<List<Resource>> getResourcesByType(
    ResourceType resourceType, {
    bool includeRemoved = true,
    String? langCode,
  }) async => [];

  @override
  void addResourceChangeListener(
    ResourceType type,
    void Function(ResourceType type, String id) listener,
  ) {}

  @override
  void removeResourceChangeListener(
    ResourceType type,
    void Function(ResourceType type, String id) listener,
  ) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeDownloadService implements DownloadService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeBibleService implements BibleService {
  @override
  ResourceLanguageTextDirection get currentTextDirection =>
      ResourceLanguageTextDirection.ltr;
  @override
  void addBibleResourceChangeListener(BibleResourceChangeListener listener) {}
  @override
  void removeBibleResourceChangeListener(
    BibleResourceChangeListener listener,
  ) {}
  @override
  Future<bool> bibleExists(String bibleId) async => true;
  @override
  Future<List<UsfmLine>> getChapter(
    int bookId,
    int chapter, {
    required String bibleId,
    void Function(String bibleId)? onDatabaseMissing,
  }) async => [];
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
