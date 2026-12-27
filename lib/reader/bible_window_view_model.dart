import 'package:flutter/foundation.dart';
import 'package:gbt/data/bible_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:scripture/scripture.dart';

class BibleChapterContent {
  const BibleChapterContent({required this.lines, required this.textDirection});

  final List<UsfmLine> lines;
  final ResourceLanguageTextDirection textDirection;
}

class BibleWindowViewModel extends ChapterWindowViewModel<BibleChapterContent> {
  final _bibleRepository = getIt<BibleRepository>();
  final _resourceService = getIt<ResourceService>();

  BibleWindowViewModel({
    required String bibleId,
    required super.initialReference,
    this.onAcquisitionUnavailable,
    super.windowRadius = 2,
  }) : super(sourceId: bibleId) {
    _textDirection = _fetchTextDirection();
  }

  final VoidCallback? onAcquisitionUnavailable;

  late final Future<ResourceLanguageTextDirection> _textDirection;

  @override
  Future<BibleChapterContent> loadChapter(ChapterWindowKey key) async {
    try {
      final lines = await _fetchChapter(key);
      return BibleChapterContent(
        lines: List.unmodifiable(lines),
        textDirection: await _textDirection,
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

  Future<ResourceLanguageTextDirection> _fetchTextDirection() async {
    try {
      final language = await _resourceService.getLanguageForResource(
        ResourceType.bible,
        sourceId,
      );
      return language?.textDirection ?? ResourceLanguageTextDirection.ltr;
    } catch (_) {
      return ResourceLanguageTextDirection.ltr;
    }
  }
}
