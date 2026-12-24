import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:gbt/common/book_name.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/ui/common/verse_list_item.dart';
import 'package:gbt/ui/common/word_popup.dart';
import 'package:material_ui/material_ui.dart';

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

class VerseResultsList extends StatefulWidget {
  const VerseResultsList({
    super.key,
    required this.loader,
    required this.textDirection,
    this.onReferenceTapped,
    this.pageSize = defaultVerseResultsPageSize,
  });

  final VerseResultsLoader loader;
  final TextDirection textDirection;
  final void Function(Reference reference)? onReferenceTapped;
  final int pageSize;

  @override
  State<VerseResultsList> createState() => _VerseResultsListState();
}

class _LoadedPage {
  const _LoadedPage({
    required this.start,
    required this.end,
    required this.results,
  });

  final int start;
  final int end;
  final List<VerseResult> results;
}

class _WindowItem {
  const _WindowItem({required this.offset, required this.result});

  final int offset;
  final VerseResult result;
}

class _Anchor {
  const _Anchor({required this.offset});

  final int offset;
}

class _TrackedVerseResult extends StatefulWidget {
  const _TrackedVerseResult({
    super.key,
    required this.offset,
    required this.onBuilt,
    required this.onUnbuilt,
    required this.child,
  });

  final int offset;
  final void Function(int offset, BuildContext context) onBuilt;
  final void Function(int offset, BuildContext context) onUnbuilt;
  final Widget child;

  @override
  State<_TrackedVerseResult> createState() => _TrackedVerseResultState();
}

class _TrackedVerseResultState extends State<_TrackedVerseResult> {
  @override
  void initState() {
    super.initState();
    widget.onBuilt(widget.offset, context);
  }

  @override
  void didUpdateWidget(covariant _TrackedVerseResult oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.offset != widget.offset) {
      widget.onUnbuilt(oldWidget.offset, context);
      widget.onBuilt(widget.offset, context);
    }
  }

  @override
  void dispose() {
    widget.onUnbuilt(widget.offset, context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _VerseResultsListState extends State<VerseResultsList> {
  static const _bufferPages = 1;

  final _scrollController = ScrollController();
  final _listKey = GlobalKey();
  final _wordsFutures = <Reference, Future<List<HebrewGreekWord>>>{};
  final _pages = <_LoadedPage>[];
  final _builtOffsets = <int>{};
  final _rowContexts = <int, BuildContext>{};

  List<_WindowItem> _items = const [];
  int _totalCount = 0;
  int? _previousCursor;
  int? _nextCursor;
  bool _isLoadingInitial = false;
  bool _isLoadingForward = false;
  bool _isLoadingBackward = false;
  bool _isReloading = false;
  int _generation = 0;
  bool _evaluationScheduled = false;

  @override
  void initState() {
    super.initState();
    _isLoadingInitial = true;
    unawaited(_loadInitial());
  }

  @override
  void didUpdateWidget(covariant VerseResultsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loader != widget.loader) {
      unawaited(_reloadCurrentWindow());
    }
  }

  @override
  void dispose() {
    _generation++;
    _scrollController.dispose();
    super.dispose();
  }

  void _applyFirstPage(VerseResultsPage page) {
    _totalCount = page.totalCount;
    _pages.clear();
    if (page.results.isNotEmpty) {
      _pages.add(
        _LoadedPage(
          start: 0,
          end: page.results.length,
          results: List.unmodifiable(page.results),
        ),
      );
    }
    _isLoadingInitial = false;
    _isLoadingForward = false;
    _isLoadingBackward = false;
    _isReloading = false;
    _wordsFutures.clear();
    _syncFromPages();
  }

  Future<void> _loadInitial() async {
    final generation = ++_generation;
    try {
      final page = await widget.loader(
        cursor: null,
        limit: widget.pageSize,
        direction: VerseResultsDirection.forward,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _applyFirstPage(page);
      });
      _scheduleEvaluation();
    } catch (error, stackTrace) {
      log.error(
        'Error loading verse results',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _isLoadingInitial = false;
      });
    }
  }

  Future<void> _reloadCurrentWindow() async {
    final initialAnchor = _captureAnchor();
    final generation = ++_generation;
    _isReloading = true;
    _isLoadingForward = false;
    _isLoadingBackward = false;
    if (_pages.isEmpty) {
      _isLoadingInitial = true;
    }

    final ranges = [
      for (final page in _pages) (start: page.start, end: page.end),
    ];

    try {
      final newPages = <_LoadedPage>[];
      int? newTotalCount;

      if (ranges.isEmpty) {
        final page = await widget.loader(
          cursor: null,
          limit: widget.pageSize,
          direction: VerseResultsDirection.forward,
        );
        if (!mounted || generation != _generation) return;
        newTotalCount = page.totalCount;
        if (page.results.isNotEmpty) {
          newPages.add(
            _LoadedPage(
              start: 0,
              end: page.results.length,
              results: List.unmodifiable(page.results),
            ),
          );
        }
      } else {
        for (final range in ranges) {
          final length = range.end - range.start;
          if (length <= 0) continue;
          final page = await widget.loader(
            cursor: range.start,
            limit: length,
            direction: VerseResultsDirection.forward,
          );
          if (!mounted || generation != _generation) return;
          newTotalCount = page.totalCount;
          if (page.results.isEmpty) continue;
          newPages.add(
            _LoadedPage(
              start: range.start,
              end: range.start + page.results.length,
              results: List.unmodifiable(page.results),
            ),
          );
        }
        if (newPages.isEmpty) {
          final page = await widget.loader(
            cursor: null,
            limit: widget.pageSize,
            direction: VerseResultsDirection.forward,
          );
          if (!mounted || generation != _generation) return;
          newTotalCount = page.totalCount;
          if (page.results.isNotEmpty) {
            newPages.add(
              _LoadedPage(
                start: 0,
                end: page.results.length,
                results: List.unmodifiable(page.results),
              ),
            );
          }
        }
      }

      if (!mounted || generation != _generation) return;
      final anchor = _captureAnchor() ?? initialAnchor;
      setState(() {
        _isReloading = false;
        _isLoadingInitial = false;
        _pages
          ..clear()
          ..addAll(newPages);
        _totalCount = newTotalCount ?? _totalCount;
        _wordsFutures.clear();
        _syncFromPages();
      });
      _restoreAnchor(anchor, generation);
      _scheduleEvaluation();
    } catch (error, stackTrace) {
      log.error(
        'Error reloading verse results',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _isReloading = false;
        _isLoadingInitial = false;
      });
    }
  }

  Future<void> _loadForward() async {
    if (_isReloading ||
        _isLoadingInitial ||
        _isLoadingForward ||
        _nextCursor == null) {
      return;
    }
    final generation = _generation;
    final cursor = _nextCursor!;
    final limit = widget.pageSize;
    setState(() {
      _isLoadingForward = true;
    });

    try {
      final page = await widget.loader(
        cursor: cursor,
        limit: limit,
        direction: VerseResultsDirection.forward,
      );
      if (!mounted || generation != _generation) return;
      if (page.results.isEmpty) {
        setState(() {
          _isLoadingForward = false;
          if (_nextCursor == cursor) {
            _nextCursor = null;
          }
        });
        return;
      }

      final record = _LoadedPage(
        start: cursor,
        end: cursor + page.results.length,
        results: List.unmodifiable(page.results),
      );
      setState(() {
        _isLoadingForward = false;
        _totalCount = page.totalCount;
        _addPage(record);
      });
      _scheduleEvaluation();
    } catch (error, stackTrace) {
      log.error(
        'Error loading next verse results page',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _isLoadingForward = false;
      });
    }
  }

  Future<void> _loadBackward() async {
    if (_isReloading ||
        _isLoadingInitial ||
        _isLoadingBackward ||
        _previousCursor == null) {
      return;
    }
    final generation = _generation;
    final cursor = _previousCursor!;
    final limit = widget.pageSize;
    setState(() {
      _isLoadingBackward = true;
    });

    try {
      final page = await widget.loader(
        cursor: cursor,
        limit: limit,
        direction: VerseResultsDirection.backward,
      );
      if (!mounted || generation != _generation) return;
      if (page.results.isEmpty) {
        setState(() {
          _isLoadingBackward = false;
          if (_previousCursor == cursor) {
            _previousCursor = null;
          }
        });
        return;
      }

      final start = cursor - page.results.length;
      final record = _LoadedPage(
        start: start,
        end: cursor,
        results: List.unmodifiable(page.results),
      );
      final position = _scrollPosition;
      final oldPixels = position?.pixels;
      final oldMaxScrollExtent = position?.maxScrollExtent;

      setState(() {
        _isLoadingBackward = false;
        _totalCount = page.totalCount;
        _addPage(record);
      });

      if (position != null && oldPixels != null && oldMaxScrollExtent != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              generation != _generation ||
              !_scrollController.hasClients) {
            return;
          }
          final newPosition = _scrollController.position;
          final delta = newPosition.maxScrollExtent - oldMaxScrollExtent;
          final target = (oldPixels + delta).clamp(
            0.0,
            newPosition.maxScrollExtent,
          );
          if ((newPosition.pixels - target).abs() > 0.5) {
            newPosition.jumpTo(target);
          }
          _scheduleEvaluation();
        });
      }
      _scheduleEvaluation();
    } catch (error, stackTrace) {
      log.error(
        'Error loading previous verse results page',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _isLoadingBackward = false;
      });
    }
  }

  void _addPage(_LoadedPage page) {
    _pages.add(page);
    _pages.sort((a, b) => a.start.compareTo(b.start));
    _syncFromPages();
  }

  void _syncFromPages() {
    final items = <_WindowItem>[];
    for (final page in _pages) {
      for (var i = 0; i < page.results.length; i++) {
        items.add(_WindowItem(offset: page.start + i, result: page.results[i]));
      }
    }
    _items = List.unmodifiable(items);
    _previousCursor = _pages.isNotEmpty && _pages.first.start > 0
        ? _pages.first.start
        : null;
    _nextCursor = _pages.isNotEmpty && _pages.last.end < _totalCount
        ? _pages.last.end
        : null;
  }

  void _forgetPage(_LoadedPage page) {
    for (final result in page.results) {
      _wordsFutures.remove(result.reference);
    }
  }

  void _removeFrontPages(int count) {
    final generation = _generation;
    final position = _scrollPosition;
    final oldPixels = position?.pixels;
    final oldMaxScrollExtent = position?.maxScrollExtent;

    setState(() {
      final removed = _pages.sublist(0, count);
      _pages.removeRange(0, count);
      for (final page in removed) {
        _forgetPage(page);
      }
      _syncFromPages();
    });

    if (position != null && oldPixels != null && oldMaxScrollExtent != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            generation != _generation ||
            !_scrollController.hasClients) {
          return;
        }
        final newPosition = _scrollController.position;
        final delta = newPosition.maxScrollExtent - oldMaxScrollExtent;
        final target = (oldPixels + delta).clamp(
          0.0,
          newPosition.maxScrollExtent,
        );
        if ((newPosition.pixels - target).abs() > 0.5) {
          newPosition.jumpTo(target);
        }
        _scheduleEvaluation();
      });
    }
  }

  void _scheduleEvaluation() {
    if (_evaluationScheduled) return;
    _evaluationScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _evaluationScheduled = false;
      if (!mounted) return;
      _evaluateWindow();
    });
  }

  void _evaluateWindow() {
    if (_isReloading || _isLoadingInitial || _pages.isEmpty) {
      _maybeLoadMore();
      return;
    }
    if (_builtOffsets.isEmpty) {
      _maybeLoadMore();
      return;
    }

    final minBuilt = _builtOffsets.reduce(math.min);
    final maxBuilt = _builtOffsets.reduce(math.max);
    final buffer = widget.pageSize * _bufferPages;

    var evictedBack = 0;
    while (_pages.length - evictedBack > 1) {
      final page = _pages[_pages.length - 1 - evictedBack];
      if (page.start >= maxBuilt + 1 + buffer) {
        evictedBack++;
      } else {
        break;
      }
    }
    if (evictedBack > 0) {
      setState(() {
        final removeStart = _pages.length - evictedBack;
        final removed = _pages.sublist(removeStart);
        _pages.removeRange(removeStart, _pages.length);
        for (final page in removed) {
          _forgetPage(page);
        }
        _syncFromPages();
      });
      _scheduleEvaluation();
      return;
    }

    var evictedFront = 0;
    while (_pages.length - evictedFront > 1) {
      final page = _pages[evictedFront];
      if (page.end <= minBuilt - buffer) {
        evictedFront++;
      } else {
        break;
      }
    }
    if (evictedFront > 0) {
      _removeFrontPages(evictedFront);
      _scheduleEvaluation();
      return;
    }

    _maybeLoadMore();
  }

  void _maybeLoadMore() {
    if (!mounted || _isReloading || _isLoadingInitial) return;
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (_nextCursor != null && position.extentAfter < 200) {
      unawaited(_loadForward());
    }
    if (_previousCursor != null && position.pixels < 200) {
      unawaited(_loadBackward());
    }
  }

  void _onRowBuilt(int offset, BuildContext context) {
    _builtOffsets.add(offset);
    _rowContexts[offset] = context;
    _scheduleEvaluation();
  }

  void _onRowUnbuilt(int offset, BuildContext context) {
    if (identical(_rowContexts[offset], context)) {
      _rowContexts.remove(offset);
      _builtOffsets.remove(offset);
    }
    _scheduleEvaluation();
  }

  RenderBox? _viewportBox() {
    final renderObject = _listKey.currentContext?.findRenderObject();
    if (renderObject is RenderBox &&
        renderObject.attached &&
        renderObject.hasSize) {
      return renderObject;
    }
    return null;
  }

  _Anchor? _captureAnchor() {
    final viewportBox = _viewportBox();
    if (viewportBox == null) return null;
    final viewportTop = viewportBox.localToGlobal(Offset.zero).dy;

    for (final offset in _builtOffsets) {
      final context = _rowContexts[offset];
      final renderObject = context?.findRenderObject();
      if (renderObject is! RenderBox ||
          !renderObject.attached ||
          !renderObject.hasSize) {
        continue;
      }
      final top = renderObject.localToGlobal(Offset.zero).dy;
      final bottom = top + renderObject.size.height;
      if (top <= viewportTop && bottom > viewportTop) {
        return _Anchor(offset: offset);
      }
    }
    return null;
  }

  void _restoreAnchor(_Anchor? anchor, int generation) {
    if (anchor == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          generation != _generation ||
          !_scrollController.hasClients) {
        return;
      }
      final viewportBox = _viewportBox();
      if (viewportBox == null) return;
      final context = _rowContexts[anchor.offset];
      final renderObject = context?.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.attached) return;
      final viewportTop = viewportBox.localToGlobal(Offset.zero).dy;
      final newTop = renderObject.localToGlobal(Offset.zero).dy;
      final delta = newTop - viewportTop;
      if (delta.abs() <= 0.5) return;
      final position = _scrollController.position;
      final target = (position.pixels + delta).clamp(
        0.0,
        position.maxScrollExtent,
      );
      position.jumpTo(target);
      _scheduleEvaluation();
    });
  }

  ScrollPosition? get _scrollPosition =>
      _scrollController.hasClients ? _scrollController.position : null;

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification ||
        notification is ScrollUpdateNotification) {
      WordPopup.dismissActive();
    }
    if (notification is ScrollUpdateNotification ||
        notification is ScrollEndNotification) {
      if (notification.metrics.extentAfter < 200) {
        unawaited(_loadForward());
      }
      if (notification.metrics.pixels < 200) {
        unawaited(_loadBackward());
      }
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
      () => SynchronousFuture(result.words),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final items = _items;
    final textDirection = widget.textDirection;

    final content = _isLoadingInitial && items.isEmpty
        ? const Center(child: CircularProgressIndicator())
        : NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: ListView.builder(
              key: _listKey,
              controller: _scrollController,
              itemCount: items.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Center(
                    child: Text(
                      l10n.resultsCount(_totalCount),
                      style: theme.textTheme.headlineSmall,
                      textDirection: TextDirection.ltr,
                    ),
                  );
                }

                final item = items[index - 1];
                final result = item.result;
                final reference = result.reference;
                return _TrackedVerseResult(
                  key: ValueKey(reference),
                  offset: item.offset,
                  onBuilt: _onRowBuilt,
                  onUnbuilt: _onRowUnbuilt,
                  child: VerseListItem(
                    wordsFuture: _wordsFor(result),
                    highlightPredicate: result.isWordHighlighted,
                    formattedReference: _formatReference(context, reference),
                    textDirection: textDirection,
                    onReferenceTapped: widget.onReferenceTapped == null
                        ? null
                        : () => widget.onReferenceTapped!(reference),
                    parallelVerses: result.parallelVerses,
                  ),
                );
              },
            ),
          );

    return Directionality(textDirection: textDirection, child: content);
  }
}
