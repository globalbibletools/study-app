import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/ui/common/verse_list_item.dart';

const int defaultVerseResultsPageSize = 25;

enum VerseResultsDirection { forward, backward }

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

class VerseResultsPage {
  const VerseResultsPage({
    required this.results,
    required this.previousCursor,
    required this.nextCursor,
    required this.totalCount,
  });

  final List<VerseResult> results;
  final int? previousCursor;
  final int? nextCursor;
  final int totalCount;
}

typedef VerseResultsLoader =
    Future<VerseResultsPage> Function({
      required int? cursor,
      required int limit,
      required VerseResultsDirection direction,
    });
