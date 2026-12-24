import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:gbt/common/book_name.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/design/components/windowed_list.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/ui/common/verse_list_item.dart';
import 'package:gbt/ui/common/word_popup.dart';
import 'package:material_ui/material_ui.dart';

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

class VerseResultsList extends StatefulWidget {
  const VerseResultsList({
    super.key,
    required this.loader,
    required this.textDirection,
    this.onReferenceTapped,
    this.pageSize = defaultWindowedListPageSize,
  });

  final WindowedListLoader<VerseResult> loader;
  final TextDirection textDirection;
  final void Function(Reference reference)? onReferenceTapped;
  final int pageSize;

  @override
  State<VerseResultsList> createState() => _VerseResultsListState();
}

class _VerseResultsListState extends State<VerseResultsList> {
  final _wordsFutures = Expando<Future<List<HebrewGreekWord>>>();

  Future<List<HebrewGreekWord>> _wordsFor(VerseResult result) {
    return _wordsFutures[result] ??= SynchronousFuture(result.words);
  }

  String _formatReference(BuildContext context, Reference reference) {
    final bookName = bookNameForId(context, reference.bookId);
    return '$bookName ${reference.chapter}:${reference.verse}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final textDirection = widget.textDirection;

    return Directionality(
      textDirection: textDirection,
      child: WindowedListView<VerseResult>(
        loader: widget.loader,
        pageSize: widget.pageSize,
        itemKey: (result) => ValueKey(result.reference),
        onScrolled: WordPopup.dismissActive,
        onError: (error, stackTrace) {
          log.error(
            'Error loading verse results',
            error: error,
            stackTrace: stackTrace,
          );
        },
        headerBuilder: (context, totalCount) {
          return Center(
            child: Text(
              l10n.resultsCount(totalCount),
              style: theme.textTheme.headlineSmall,
              textDirection: TextDirection.ltr,
            ),
          );
        },
        itemBuilder: (context, result) {
          final reference = result.reference;
          return VerseListItem(
            wordsFuture: _wordsFor(result),
            highlightPredicate: result.isWordHighlighted,
            formattedReference: _formatReference(context, reference),
            textDirection: textDirection,
            onReferenceTapped: widget.onReferenceTapped == null
                ? null
                : () => widget.onReferenceTapped!(reference),
            parallelVerses: result.parallelVerses,
          );
        },
      ),
    );
  }
}
