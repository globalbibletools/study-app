import 'package:flutter/widgets.dart';
import 'package:gbt/reader/ui/scroll/verse_sync_layout.dart';

ChapterGeometry? measureChapterGeometry({
  required BuildContext chapterContext,
  required GlobalKey titleKey,
  required Map<int, VerseSpan> spans,
}) {
  if (spans.isEmpty) return null;
  final chapterBox = chapterContext.findRenderObject();
  if (chapterBox is! RenderBox || !chapterBox.hasSize) return null;

  final headings = <HeadingRect>[];
  final titleBox = titleKey.currentContext?.findRenderObject();
  if (titleBox is RenderBox && titleBox.attached && titleBox.hasSize) {
    final top = titleBox.localToGlobal(Offset.zero, ancestor: chapterBox).dy;
    headings.add(HeadingRect(top: top, bottom: top + titleBox.size.height));
  }

  return buildGeometry(
    spans: spans,
    headings: headings,
    height: chapterBox.size.height,
  );
}
