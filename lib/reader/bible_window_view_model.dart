import 'package:flutter/foundation.dart';
import 'package:gbt/resources/resource_acquisition.dart';
import 'package:gbt/resources/resource_language.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:scripture/scripture.dart';

class BibleChapterContent {
  const BibleChapterContent({required this.lines, required this.textDirection});

  final List<UsfmLine> lines;
  final ResourceLanguageTextDirection textDirection;
}

class BibleWindowViewModel extends ChapterWindowViewModel<BibleChapterContent> {
  BibleWindowViewModel({
    required BibleService bibleService,
    required super.bibleNavigation,
    required ValueListenable<String> currentBible,
    required super.initialReference,
    VoidCallback? onAcquisitionUnavailable,
    super.windowRadius = 2,
  }) : super(
         load: (key) async {
           try {
             final lines = await bibleService.getChapter(
               key.bookId,
               key.chapter,
               bibleId: key.sourceId,
             );
             return BibleChapterContent(
               lines: List.unmodifiable(lines),
               textDirection: bibleService.currentTextDirection,
             );
           } on ResourceAcquisitionDeclinedException {
             onAcquisitionUnavailable?.call();
             rethrow;
           }
         },
         initialSourceId: currentBible.value,
         sourceIdListenable: currentBible,
       );
}
