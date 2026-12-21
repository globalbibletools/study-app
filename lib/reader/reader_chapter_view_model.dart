import 'package:flutter/foundation.dart';
import 'package:scripture/scripture.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/services/gloss/gloss_service.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/resources/resource_language.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/common/resource_language_text_direction.dart';
import 'package:gbt/ui/common/word_popup.dart';

class ReaderChapterViewModel {
  late final _hebrewGreekDb = getIt<HebrewGreekDatabase>();
  late final _glossService = getIt<GlossService>();
  late final _bibleService = getIt<BibleService>();
  late final _settings = getIt<UserSettings>();

  final _hebrewGreekWordsNotifier = ValueNotifier<List<HebrewGreekWord>>([]);
  ValueListenable<List<HebrewGreekWord>> get hebrewGreekWords =>
      _hebrewGreekWordsNotifier;

  final _translationNotifier = ValueNotifier<List<UsfmLine>?>(null);
  ValueListenable<List<UsfmLine>?> get translation => _translationNotifier;

  ResourceLanguageTextDirection _textDirection =
      ResourceLanguageTextDirection.ltr;
  ResourceLanguageTextDirection get textDirection => _textDirection;

  bool get bibleChanged =>
      _settings.currentBible != _bibleService.currentBibleId;

  bool _disposed = false;
  int _chapterLoadToken = 0;
  bool _hebrewGreekLoading = false;
  bool _hebrewGreekLoaded = false;
  int _translationLoadToken = 0;
  bool _translationLoaded = false;
  String? _translationBibleId;

  Future<void> loadHebrewGreek(int bookId, int chapter) async {
    if (_disposed || _hebrewGreekLoading || _hebrewGreekLoaded) return;
    _hebrewGreekLoading = true;
    final token = ++_chapterLoadToken;
    _hebrewGreekWordsNotifier.value = [];
    final words = await _hebrewGreekDb.getChapter(bookId, chapter);
    _hebrewGreekLoading = false;
    if (_disposed || token != _chapterLoadToken) return;
    _hebrewGreekWordsNotifier.value = words;
    _hebrewGreekLoaded = true;
  }

  Future<void> loadTranslation(
    int bookId,
    int chapter, {
    void Function(String bibleId)? onDatabaseMissing,
  }) async {
    if (_disposed) return;
    final targetBibleId = _settings.currentBible;
    if (_translationLoaded &&
        !bibleChanged &&
        _translationBibleId == targetBibleId) {
      return;
    }

    _translationBibleId = targetBibleId;
    final token = ++_translationLoadToken;
    var databaseMissing = false;
    final lines = await _bibleService.getChapter(
      bookId,
      chapter,
      onDatabaseMissing: (bibleId) {
        databaseMissing = true;
        onDatabaseMissing?.call(bibleId);
      },
    );
    if (_disposed || token != _translationLoadToken) return;
    _translationNotifier.value = lines;
    _textDirection = _bibleService.currentTextDirection;
    _translationLoaded = !databaseMissing;
  }

  Future<WordPopup?> getPopupTextForId(
    String wordId,
    void Function(String)? onGlossDownloadNeeded,
  ) async {
    final gloss = await _glossService.glossForId(
      wordId: wordId,
      onDatabaseMissing: onGlossDownloadNeeded,
    );
    if (gloss == null || gloss.gloss.isEmpty) return null;
    return WordPopup(
      text: gloss.gloss,
      isAiGenerated: gloss.isAiGenerated,
      textDirection: gloss.textDirection.toTextDirection,
    );
  }

  String getVerseText(int verse) {
    if (_disposed) return '';
    final words = _hebrewGreekWordsNotifier.value;
    final verseWords = words.where((w) => w.reference.verse == verse).toList();

    if (verseWords.isEmpty) return '';

    final buffer = StringBuffer();
    // Maqaph (Hebrew hyphen) indicates words should be connected without space.
    const maqaph = '־';

    for (int i = 0; i < verseWords.length; i++) {
      final text = verseWords[i].text;
      buffer.write(text);

      // Add space if it's not the last word and doesn't end with a maqaph
      if (i < verseWords.length - 1 && !text.endsWith(maqaph)) {
        buffer.write(' ');
      }
    }
    return buffer.toString();
  }

  void dispose() {
    _disposed = true;
    _chapterLoadToken++;
    _translationLoadToken++;
    _hebrewGreekWordsNotifier.dispose();
    _translationNotifier.dispose();
  }
}
