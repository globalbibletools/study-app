import 'package:flutter/foundation.dart';
import 'package:scripture/scripture.dart';
import 'package:gbt/domains/bible_core/word.dart';
import 'package:gbt/domains/bible_core/original_text_query_service.dart';
import 'package:gbt/domains/bible_core/bible_query_service.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/logging/log.dart';
import 'package:gbt/services/service_locator.dart';

class ReaderChapterViewModel {
  ReaderChapterViewModel({VoidCallback? onTranslationUnavailable})
    : _onTranslationUnavailable = onTranslationUnavailable;

  final VoidCallback? _onTranslationUnavailable;

  late final _originalTextQueryService = getIt<OriginalTextQueryService>();
  late final _bibleQueryService = getIt<BibleQueryService>();
  late final _resourceService = getIt<ResourceService>();
  late final _resourceQueryService = getIt<ResourceQueryService>();

  final _hebrewGreekWordsNotifier = ValueNotifier<List<HebrewGreekWord>>([]);
  ValueListenable<List<HebrewGreekWord>> get hebrewGreekWords =>
      _hebrewGreekWordsNotifier;

  final _translationNotifier = ValueNotifier<List<UsfmLine>?>(null);
  ValueListenable<List<UsfmLine>?> get translation => _translationNotifier;

  ResourceLanguageTextDirection _textDirection =
      ResourceLanguageTextDirection.ltr;
  ResourceLanguageTextDirection get textDirection => _textDirection;

  bool _disposed = false;
  int _chapterLoadToken = 0;
  bool _hebrewGreekLoading = false;
  bool _hebrewGreekLoaded = false;
  int _translationLoadToken = 0;
  bool _translationRequested = false;
  bool _translationInvalidated = false;
  bool _translationLoaded = false;
  String? _translationBibleId;

  bool get translationNeedsReload =>
      _translationRequested && _translationInvalidated;

  bool invalidateTranslation({String? bibleId}) {
    if (_disposed || !_translationRequested) return false;
    if (bibleId != null && _translationBibleId != bibleId) return false;
    _translationInvalidated = true;
    _translationLoaded = false;
    _translationLoadToken++;
    return true;
  }

  Future<void> loadHebrewGreek(int bookId, int chapter) async {
    if (_disposed || _hebrewGreekLoading || _hebrewGreekLoaded) return;
    _hebrewGreekLoading = true;
    final token = ++_chapterLoadToken;
    _hebrewGreekWordsNotifier.value = [];
    final words = await _originalTextQueryService.getChapter(bookId, chapter);
    _hebrewGreekLoading = false;
    if (_disposed || token != _chapterLoadToken) return;
    _hebrewGreekWordsNotifier.value = words;
    _hebrewGreekLoaded = true;
  }

  Future<void> loadTranslation(
    int bookId,
    int chapter, {
    required String bibleId,
  }) async {
    if (_disposed) return;
    _translationRequested = true;
    _translationInvalidated = false;
    if (_translationLoaded && _translationBibleId == bibleId) {
      return;
    }

    _translationBibleId = bibleId;
    final token = ++_translationLoadToken;
    try {
      final lines = await _loadChapter(bookId, chapter, bibleId);
      final direction = await _loadTextDirection(bibleId);
      if (_disposed || token != _translationLoadToken) return;
      _translationNotifier.value = lines;
      _textDirection = direction;
      _translationLoaded = true;
    } on ResourceAcquisitionException {
      if (_disposed || token != _translationLoadToken) return;
      _translationNotifier.value = const [];
      _translationLoaded = false;
      _onTranslationUnavailable?.call();
    }
  }

  Future<List<UsfmLine>> _loadChapter(
    int bookId,
    int chapter,
    String bibleId,
  ) async {
    try {
      return await _bibleQueryService.getChapter(bibleId, bookId, chapter);
    } on ResourceMissingException {
      await _resourceService.acquireResource(
        ResourceType.bible,
        bibleId,
        respectDeclineCache: false,
      );
    }

    try {
      return await _bibleQueryService.getChapter(bibleId, bookId, chapter);
    } on ResourceMissingException catch (e) {
      throw ResourceAcquisitionFailedException(
        ResourceType.bible,
        bibleId,
        cause: e,
      );
    }
  }

  Future<ResourceLanguageTextDirection> _loadTextDirection(
    String bibleId,
  ) async {
    try {
      final language = await _resourceQueryService.getLanguageForResource(
        ResourceType.bible,
        bibleId,
      );
      return language?.textDirection ?? ResourceLanguageTextDirection.ltr;
    } catch (e, stackTrace) {
      error(
        'Failed to load language for ${ResourceType.bible.name} $bibleId',
        error: e,
        stackTrace: stackTrace,
      );
      return ResourceLanguageTextDirection.ltr;
    }
  }

  String getVerseText(int verse) {
    if (_disposed) return '';
    final words = _hebrewGreekWordsNotifier.value;
    final verseWords = words.where((w) => w.reference.verse == verse).toList();

    if (verseWords.isEmpty) return '';

    final buffer = StringBuffer();
    const maqaph = '־';

    for (int i = 0; i < verseWords.length; i++) {
      final text = verseWords[i].text;
      buffer.write(text);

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
