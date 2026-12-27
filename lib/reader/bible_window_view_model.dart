import 'package:flutter/foundation.dart';
import 'package:gbt/data/bible_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:scripture/scripture.dart';

class BibleChapterContent {
  const BibleChapterContent({required this.lines, required this.textDirection});

  final List<UsfmLine> lines;
  final ResourceLanguageTextDirection textDirection;
}

class BibleWindowViewModel extends ChapterWindowViewModel<BibleChapterContent> {
  BibleWindowViewModel({
    required BibleRepository bibleRepository,
    required ResourceService resourceService,
    required String bibleId,
    required super.initialReference,
    VoidCallback? onAcquisitionUnavailable,
    super.windowRadius = 2,
  }) : super(
         load: (key) async {
           try {
             final lines = await _loadChapter(
               bibleRepository,
               resourceService,
               key,
             );
             return BibleChapterContent(
               lines: List.unmodifiable(lines),
               textDirection: await _textDirection(
                 resourceService,
                 key.sourceId,
               ),
             );
           } on ResourceAcquisitionException {
             onAcquisitionUnavailable?.call();
             rethrow;
           }
         },
         sourceId: bibleId,
       );

  static Future<List<UsfmLine>> _loadChapter(
    BibleRepository bibleRepository,
    ResourceService resourceService,
    ChapterWindowKey key,
  ) async {
    Future<List<UsfmLine>> fetch() =>
        bibleRepository.getChapter(key.sourceId, key.bookId, key.chapter);

    try {
      return await fetch();
    } on ResourceMissingException {
      await resourceService.acquireResource(
        ResourceType.bible,
        key.sourceId,
        respectDeclineCache: false,
      );
    }

    try {
      return await fetch();
    } on ResourceMissingException catch (e) {
      throw ResourceAcquisitionFailedException(
        ResourceType.bible,
        key.sourceId,
        cause: e,
      );
    }
  }

  static Future<ResourceLanguageTextDirection> _textDirection(
    ResourceService resourceService,
    String bibleId,
  ) async {
    try {
      final language = await resourceService.getLanguageForResource(
        ResourceType.bible,
        bibleId,
      );
      return language?.textDirection ?? ResourceLanguageTextDirection.ltr;
    } catch (_) {
      return ResourceLanguageTextDirection.ltr;
    }
  }
}
