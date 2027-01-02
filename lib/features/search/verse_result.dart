import 'dart:ui' show TextDirection;

import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/word.dart';

class ParallelVerseData {
  final String bibleId;
  final String badge;
  final String text;
  final TextDirection textDirection;

  const ParallelVerseData({
    required this.bibleId,
    required this.badge,
    required this.text,
    this.textDirection = TextDirection.ltr,
  });
}

class VerseResult {
  const VerseResult({
    required this.reference,
    required this.words,
    required this.highlightedWordIds,
    this.parallelVerses = const [],
  });

  final Reference reference;
  final List<HebrewGreekWord> words;
  final Set<String> highlightedWordIds;
  final List<ParallelVerseData> parallelVerses;

  bool isWordHighlighted(HebrewGreekWord word) =>
      highlightedWordIds.contains(word.id);
}
