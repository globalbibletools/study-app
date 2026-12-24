import 'dart:math' as math;

import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/ui/common/verse_list_item.dart';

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
  const VerseResultsPage({required this.results, this.nextCursor});

  final List<VerseResult> results;
  final int? nextCursor;
}

typedef VerseResultsLoader = Future<VerseResultsPage> Function(int? cursor);

VerseResultsLoader fullListVerseResultsLoader({
  required Future<List<Reference>> Function() query,
  required Future<VerseResult> Function(Reference reference) loadResult,
  int pageSize = 50,
}) {
  assert(pageSize > 0);
  Future<List<Reference>>? allFuture;
  return (cursor) async {
    final future = allFuture ??= query();
    final List<Reference> all;
    try {
      all = await future;
    } catch (_) {
      if (allFuture == future) allFuture = null;
      rethrow;
    }

    final start = cursor ?? 0;
    if (start >= all.length) {
      return const VerseResultsPage(results: [], nextCursor: null);
    }

    final end = math.min(start + pageSize, all.length);
    final references = all.sublist(start, end);
    final results = await Future.wait(references.map(loadResult));
    return VerseResultsPage(
      results: List.unmodifiable(results),
      nextCursor: end < all.length ? end : null,
    );
  };
}
