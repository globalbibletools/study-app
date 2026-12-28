import 'package:flutter/foundation.dart';
import 'package:gbt/data/bible_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:scripture/scripture.dart';

class BibleChapterContent {
  const BibleChapterContent({required this.lines});

  final List<UsfmLine> lines;
}

class BibleWindowViewModel extends ChapterWindowViewModel<BibleChapterContent> {
  final _bibleRepository = getIt<BibleRepository>();
  final _resourceService = getIt<ResourceService>();

  BibleWindowViewModel({
    required String bibleId,
    required super.initialReference,
    this.onAcquisitionUnavailable,
    super.evictionRadius = 3,
  }) : super(sourceId: bibleId);

  final VoidCallback? onAcquisitionUnavailable;

  @override
  Future<BibleChapterContent> loadChapter(ChapterWindowKey key) async {
    try {
      return BibleChapterContent(
        lines: List.unmodifiable(await _fetchChapter(key)),
      );
    } on ResourceAcquisitionException {
      onAcquisitionUnavailable?.call();
      rethrow;
    }
  }

  Future<List<UsfmLine>> _fetchChapter(ChapterWindowKey key) async {
    Future<List<UsfmLine>> fetch() =>
        _bibleRepository.getChapter(key.sourceId, key.bookId, key.chapter);

    try {
      return await fetch();
    } on ResourceMissingException {
      await _resourceService.acquireResource(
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
}
