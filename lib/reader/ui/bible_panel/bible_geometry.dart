import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/reader/ui/scroll/verse_sync_layout.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart' as core;

Map<int, VerseSpan> measureUsfmChapterSpans({
  required BuildContext chapterContext,
  required RenderBox chapterBox,
  required List<UsfmLine> verseLines,
  required VerseLayout verseLayout,
}) {
  final passages = <RenderPassage>[];
  final seenPassages = Set<RenderPassage>.identity();

  void visitElement(Element element) {
    final renderObject = element.renderObject;
    if (renderObject is RenderPassage && seenPassages.add(renderObject)) {
      passages.add(renderObject);
    }
    element.visitChildren(visitElement);
  }

  chapterContext.visitChildElements(visitElement);
  final spans = <int, VerseSpan>{};
  if (passages.isEmpty) return spans;

  final sections = _measurementSections(verseLines, verseLayout);

  for (var i = 0; i < passages.length; i++) {
    final passage = passages[i];
    if (!passage.attached) continue;

    final passageTop = passage
        .localToGlobal(Offset.zero, ancestor: chapterBox)
        .dy;

    final renderParagraphs = <RenderParagraph>[];
    RenderBox? child = passage.firstChild;
    while (child != null) {
      if (child is RenderParagraph) renderParagraphs.add(child);
      child = (child.parentData as PassageParentData).nextSibling;
    }

    final expected = i < sections.length
        ? _expectedParagraphs(sections[i])
        : const <_ExpectedParagraph>[];
    final aligned = expected.length == renderParagraphs.length;

    for (var j = 0; j < renderParagraphs.length; j++) {
      final paragraph = renderParagraphs[j];
      final parentData = paragraph.parentData as PassageParentData;
      final top = passageTop + parentData.offset.dy;
      final bottom = top + paragraph.size.height;
      final expectedVerses = aligned && j < expected.length
          ? expected[j].verses
          : const <int>[];

      _addParagraphSpans(
        spans: spans,
        paragraph: paragraph,
        chapterBox: chapterBox,
        top: top,
        bottom: bottom,
        expectedVerses: expectedVerses,
      );
    }
  }

  return spans;
}

void _addParagraphSpans({
  required Map<int, VerseSpan> spans,
  required RenderParagraph paragraph,
  required RenderBox chapterBox,
  required double top,
  required double bottom,
  required List<int> expectedVerses,
}) {
  final measured = <({int verse, double y})>[];

  void visitRender(RenderObject renderObject) {
    if (renderObject is RenderVerseNumber) {
      final verse = _parseVerseNumber(renderObject.number);
      if (verse != null) {
        final y = renderObject
            .localToGlobal(Offset.zero, ancestor: chapterBox)
            .dy;
        measured.add((verse: verse, y: y));
      }
    }
    renderObject.visitChildren(visitRender);
  }

  paragraph.visitChildren(visitRender);
  measured.sort((a, b) => a.y.compareTo(b.y));

  final seen = <int>{};
  final unique = [
    for (final item in measured)
      if (seen.add(item.verse)) item,
  ];

  final height = bottom - top;

  final expected = <int>[];
  final expectedSeen = <int>{};
  for (final verse in expectedVerses) {
    if (expectedSeen.add(verse)) expected.add(verse);
  }

  final needsVirtual = expected.isNotEmpty && unique.length < expected.length;

  if (needsVirtual) {
    final count = expected.length;
    for (var i = 0; i < count; i++) {
      final verse = expected[i];
      final start = top + height * i / count;
      final end = top + height * (i + 1) / count;
      spans[verse] = VerseSpan(verse: verse, start: start, end: end);
    }
    return;
  }

  if (unique.isEmpty) {
    if (spans.isNotEmpty && height > 0.01) {
      final lastVerse = spans.keys.reduce(math.max);
      final previous = spans[lastVerse]!;
      spans[lastVerse] = VerseSpan(
        verse: lastVerse,
        start: previous.start,
        end: math.max(previous.end, bottom),
      );
    }
    return;
  }

  for (var i = 0; i < unique.length; i++) {
    final item = unique[i];
    final start = item.y.clamp(top, bottom);
    final end = i + 1 < unique.length
        ? unique[i + 1].y.clamp(top, bottom)
        : bottom;

    spans[item.verse] = VerseSpan(
      verse: item.verse,
      start: start,
      end: math.max(start, end),
    );
  }
}

List<List<UsfmLine>> _measurementSections(
  List<UsfmLine> verseLines,
  VerseLayout verseLayout,
) {
  if (verseLayout != VerseLayout.versePerLine) {
    return [verseLines];
  }

  final sections = <List<UsfmLine>>[];
  var current = <UsfmLine>[];
  int? verseNumber;

  for (final line in verseLines) {
    if (verseNumber == null || verseNumber == line.verse) {
      current.add(line);
    } else {
      sections.add(current);
      current = [line];
    }
    verseNumber = line.verse;
  }

  if (current.isNotEmpty) sections.add(current);
  return sections;
}

List<_ExpectedParagraph> _expectedParagraphs(List<UsfmLine> verseLines) {
  final passage = UsfmParser.parse(verseLines, showHeadings: false);
  final paragraphs = <_ExpectedParagraph>[];

  for (final paragraph in passage.paragraphs) {
    if (paragraph.format == core.ParagraphFormat.b) continue;

    final verses = <int>[];
    for (final element in paragraph.content) {
      if (element is core.VerseNumber) {
        final verse = _parseVerseNumber(element.number);
        if (verse != null) verses.add(verse);
      }
    }
    paragraphs.add(_ExpectedParagraph(verses));
  }

  return paragraphs;
}

int? _parseVerseNumber(String number) {
  final match = RegExp(r'\d+').firstMatch(number);
  if (match == null) return null;
  return int.tryParse(match.group(0)!);
}

class _ExpectedParagraph {
  const _ExpectedParagraph(this.verses);

  final List<int> verses;
}
