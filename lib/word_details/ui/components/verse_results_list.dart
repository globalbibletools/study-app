import 'dart:async';

import 'package:gbt/common/book_name.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/ui/common/verse_list_item.dart';
import 'package:gbt/ui/common/word_popup.dart';
import 'package:gbt/word_details/verse_results_view_model.dart';
import 'package:material_ui/material_ui.dart';

class VerseResultsList extends StatefulWidget {
  const VerseResultsList({
    super.key,
    required this.viewModel,
    this.onReferenceTapped,
    this.parallelVersesFor,
  });

  final VerseResultsViewModel viewModel;
  final void Function(Reference reference)? onReferenceTapped;
  final List<ParallelVerseData> Function(Reference reference)?
  parallelVersesFor;

  @override
  State<VerseResultsList> createState() => _VerseResultsListState();
}

class _VerseResultsListState extends State<VerseResultsList> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification ||
        notification is ScrollUpdateNotification) {
      WordPopup.dismissActive();
    }
    if (notification is ScrollUpdateNotification &&
        notification.metrics.extentAfter < 200) {
      unawaited(widget.viewModel.loadNextPage());
    }
    return false;
  }

  String _formatReference(BuildContext context, Reference reference) {
    final bookName = bookNameForId(context, reference.bookId);
    return '$bookName ${reference.chapter}:${reference.verse}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, child) {
        final l10n = AppLocalizations.of(context)!;
        final theme = Theme.of(context);
        final references = widget.viewModel.references;
        final textDirection = widget.viewModel.textDirection;

        return Directionality(
          textDirection: textDirection,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: ListView.builder(
              controller: _scrollController,
              itemCount: references.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Center(
                    child: Text(
                      l10n.resultsCount(references.length),
                      style: theme.textTheme.headlineSmall,
                      textDirection: TextDirection.ltr,
                    ),
                  );
                }

                final reference = references[index - 1];
                return VerseListItem(
                  key: ValueKey(reference),
                  wordsFuture: widget.viewModel.wordsForReference(reference),
                  highlightPredicate: widget.viewModel.highlightPredicate,
                  formattedReference: _formatReference(context, reference),
                  textDirection: textDirection,
                  onReferenceTapped: widget.onReferenceTapped == null
                      ? null
                      : () => widget.onReferenceTapped!(reference),
                  parallelVerses: widget.parallelVersesFor?.call(reference),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
