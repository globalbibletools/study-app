import 'dart:async';

import 'package:gbt/common/book_name.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/ui/common/verse_list_item.dart';
import 'package:gbt/ui/common/word_popup.dart';
import 'package:gbt/word_details/verse_results_loader.dart';
import 'package:material_ui/material_ui.dart';

class VerseResultsList extends StatefulWidget {
  const VerseResultsList({
    super.key,
    required this.loader,
    required this.textDirection,
    this.onReferenceTapped,
  });

  final VerseResultsLoader loader;
  final TextDirection textDirection;
  final void Function(Reference reference)? onReferenceTapped;

  @override
  State<VerseResultsList> createState() => _VerseResultsListState();
}

class _VerseResultsListState extends State<VerseResultsList> {
  final _scrollController = ScrollController();
  final _wordsFutures = <Reference, Future<List<HebrewGreekWord>>>{};

  List<VerseResult> _results = const [];
  int? _nextCursor;
  bool _hasMore = false;
  bool _isLoading = true;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_reload(showLoading: false));
  }

  @override
  void didUpdateWidget(covariant VerseResultsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loader != widget.loader) {
      unawaited(_reload());
    }
  }

  @override
  void dispose() {
    _generation++;
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _reload({bool showLoading = true}) async {
    final generation = ++_generation;
    if (showLoading) {
      setState(() {
        _results = const [];
        _nextCursor = null;
        _hasMore = false;
        _isLoading = true;
        _wordsFutures.clear();
      });
    }

    try {
      final page = await widget.loader(null);
      if (!mounted || generation != _generation) return;
      _wordsFutures.clear();
      setState(() {
        _results = List.unmodifiable(page.results);
        _nextCursor = page.nextCursor;
        _hasMore = page.nextCursor != null;
        _isLoading = false;
      });
    } catch (error, stackTrace) {
      log.error(
        'Error loading verse results',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _isLoading = false;
        _hasMore = false;
      });
    }
  }

  Future<void> _loadNextPage() async {
    if (_isLoading || !_hasMore) return;
    final generation = _generation;
    setState(() {
      _isLoading = true;
    });

    try {
      final page = await widget.loader(_nextCursor);
      if (!mounted || generation != _generation) return;
      setState(() {
        _results = [..._results, ...page.results];
        _nextCursor = page.nextCursor;
        _hasMore = page.nextCursor != null;
        _isLoading = false;
      });
    } catch (error, stackTrace) {
      log.error(
        'Error loading next verse results page',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification ||
        notification is ScrollUpdateNotification) {
      WordPopup.dismissActive();
    }
    if (notification is ScrollUpdateNotification &&
        notification.metrics.extentAfter < 200) {
      unawaited(_loadNextPage());
    }
    return false;
  }

  String _formatReference(BuildContext context, Reference reference) {
    final bookName = bookNameForId(context, reference.bookId);
    return '$bookName ${reference.chapter}:${reference.verse}';
  }

  Future<List<HebrewGreekWord>> _wordsFor(VerseResult result) {
    return _wordsFutures.putIfAbsent(
      result.reference,
      () => Future.value(result.words),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final results = _results;
    final textDirection = widget.textDirection;

    final content = _isLoading && results.isEmpty
        ? const Center(child: CircularProgressIndicator())
        : NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: ListView.builder(
              controller: _scrollController,
              itemCount: results.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Center(
                    child: Text(
                      l10n.resultsCount(results.length),
                      style: theme.textTheme.headlineSmall,
                      textDirection: TextDirection.ltr,
                    ),
                  );
                }

                final result = results[index - 1];
                final reference = result.reference;
                return VerseListItem(
                  key: ValueKey(reference),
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

    return Directionality(textDirection: textDirection, child: content);
  }
}
