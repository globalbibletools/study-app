import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const int defaultWindowedListPageSize = 25;

enum WindowedListDirection { forward, backward }

class WindowedListPage<T> {
  const WindowedListPage({
    required this.items,
    required this.previousCursor,
    required this.nextCursor,
    required this.totalCount,
  });

  final List<T> items;
  final int? previousCursor;
  final int? nextCursor;
  final int totalCount;
}

typedef WindowedListLoader<T> =
    Future<WindowedListPage<T>> Function({
      required int? cursor,
      required int limit,
      required WindowedListDirection direction,
    });

class WindowedListView<T> extends StatefulWidget {
  const WindowedListView({
    super.key,
    required this.loader,
    required this.itemBuilder,
    required this.itemKey,
    this.onTotalCountChanged,
    this.onScrolled,
    this.onError,
    this.pageSize = defaultWindowedListPageSize,
    this.bufferPages = 1,
  }) : assert(pageSize > 0),
       assert(bufferPages >= 0);

  final WindowedListLoader<T> loader;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Key Function(T item) itemKey;
  final ValueChanged<int>? onTotalCountChanged;
  final VoidCallback? onScrolled;
  final void Function(Object error, StackTrace stackTrace)? onError;
  final int pageSize;
  final int bufferPages;

  @override
  State<WindowedListView<T>> createState() => _WindowedListViewState<T>();
}

class _LoadedPage<T> {
  const _LoadedPage({
    required this.start,
    required this.end,
    required this.items,
  });

  final int start;
  final int end;
  final List<T> items;
}

class _WindowItem<T> {
  const _WindowItem({required this.offset, required this.item});

  final int offset;
  final T item;
}

class _Anchor {
  const _Anchor({required this.offset});

  final int offset;
}

class _TrackedWindowItem<T> extends StatefulWidget {
  const _TrackedWindowItem({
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
  State<_TrackedWindowItem<T>> createState() => _TrackedWindowItemState<T>();
}

class _TrackedWindowItemState<T> extends State<_TrackedWindowItem<T>> {
  @override
  void initState() {
    super.initState();
    widget.onBuilt(widget.offset, context);
  }

  @override
  void didUpdateWidget(covariant _TrackedWindowItem<T> oldWidget) {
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

class _WindowedListViewState<T> extends State<WindowedListView<T>> {
  final _scrollController = ScrollController();
  final _listKey = GlobalKey();
  final _pages = <_LoadedPage<T>>[];
  final _builtOffsets = <int>{};
  final _rowContexts = <int, BuildContext>{};

  List<_WindowItem<T>> _items = const [];
  int _totalCount = 0;
  int? _lastReportedTotalCount;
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
  void didUpdateWidget(covariant WindowedListView<T> oldWidget) {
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

  void _reportError(Object error, StackTrace stackTrace) {
    widget.onError?.call(error, stackTrace);
  }

  void _reportTotalCount() {
    if (_lastReportedTotalCount == _totalCount) return;
    _lastReportedTotalCount = _totalCount;
    widget.onTotalCountChanged?.call(_totalCount);
  }

  void _applyFirstPage(WindowedListPage<T> page) {
    _totalCount = page.totalCount;
    _pages.clear();
    if (page.items.isNotEmpty) {
      _pages.add(
        _LoadedPage(
          start: 0,
          end: page.items.length,
          items: List.unmodifiable(page.items),
        ),
      );
    }
    _isLoadingInitial = false;
    _isLoadingForward = false;
    _isLoadingBackward = false;
    _isReloading = false;
    _syncFromPages();
  }

  Future<void> _loadInitial() async {
    final generation = ++_generation;
    try {
      final page = await widget.loader(
        cursor: null,
        limit: widget.pageSize,
        direction: WindowedListDirection.forward,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _applyFirstPage(page);
      });
      _reportTotalCount();
      _scheduleEvaluation();
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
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
      final newPages = <_LoadedPage<T>>[];
      int? newTotalCount;

      if (ranges.isEmpty) {
        final page = await widget.loader(
          cursor: null,
          limit: widget.pageSize,
          direction: WindowedListDirection.forward,
        );
        if (!mounted || generation != _generation) return;
        newTotalCount = page.totalCount;
        if (page.items.isNotEmpty) {
          newPages.add(
            _LoadedPage(
              start: 0,
              end: page.items.length,
              items: List.unmodifiable(page.items),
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
            direction: WindowedListDirection.forward,
          );
          if (!mounted || generation != _generation) return;
          newTotalCount = page.totalCount;
          if (page.items.isEmpty) continue;
          newPages.add(
            _LoadedPage(
              start: range.start,
              end: range.start + page.items.length,
              items: List.unmodifiable(page.items),
            ),
          );
        }
        if (newPages.isEmpty) {
          final page = await widget.loader(
            cursor: null,
            limit: widget.pageSize,
            direction: WindowedListDirection.forward,
          );
          if (!mounted || generation != _generation) return;
          newTotalCount = page.totalCount;
          if (page.items.isNotEmpty) {
            newPages.add(
              _LoadedPage(
                start: 0,
                end: page.items.length,
                items: List.unmodifiable(page.items),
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
        _syncFromPages();
      });
      _reportTotalCount();
      _restoreAnchor(anchor, generation);
      _scheduleEvaluation();
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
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
        direction: WindowedListDirection.forward,
      );
      if (!mounted || generation != _generation) return;
      if (page.items.isEmpty) {
        setState(() {
          _isLoadingForward = false;
          if (_nextCursor == cursor) {
            _nextCursor = null;
          }
        });
        return;
      }

      final record = _LoadedPage<T>(
        start: cursor,
        end: cursor + page.items.length,
        items: List.unmodifiable(page.items),
      );
      setState(() {
        _isLoadingForward = false;
        _totalCount = page.totalCount;
        _addPage(record);
      });
      _reportTotalCount();
      _scheduleEvaluation();
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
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
        direction: WindowedListDirection.backward,
      );
      if (!mounted || generation != _generation) return;
      if (page.items.isEmpty) {
        setState(() {
          _isLoadingBackward = false;
          if (_previousCursor == cursor) {
            _previousCursor = null;
          }
        });
        return;
      }

      final start = cursor - page.items.length;
      final record = _LoadedPage<T>(
        start: start,
        end: cursor,
        items: List.unmodifiable(page.items),
      );
      final position = _scrollPosition;
      final oldPixels = position?.pixels;
      final oldMaxScrollExtent = position?.maxScrollExtent;

      setState(() {
        _isLoadingBackward = false;
        _totalCount = page.totalCount;
        _addPage(record);
      });
      _reportTotalCount();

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
      _reportError(error, stackTrace);
      if (!mounted || generation != _generation) return;
      setState(() {
        _isLoadingBackward = false;
      });
    }
  }

  void _addPage(_LoadedPage<T> page) {
    _pages.add(page);
    _pages.sort((a, b) => a.start.compareTo(b.start));
    _syncFromPages();
  }

  void _syncFromPages() {
    final items = <_WindowItem<T>>[];
    for (final page in _pages) {
      for (var i = 0; i < page.items.length; i++) {
        items.add(_WindowItem(offset: page.start + i, item: page.items[i]));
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

  void _removeFrontPages(int count) {
    final generation = _generation;
    final position = _scrollPosition;
    final oldPixels = position?.pixels;
    final oldMaxScrollExtent = position?.maxScrollExtent;

    setState(() {
      _pages.removeRange(0, count);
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
    final buffer = widget.pageSize * widget.bufferPages;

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
        _pages.removeRange(_pages.length - evictedBack, _pages.length);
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
      widget.onScrolled?.call();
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

  @override
  Widget build(BuildContext context) {
    final items = _items;
    if (_isLoadingInitial && items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: ListView.builder(
        key: _listKey,
        controller: _scrollController,
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return _TrackedWindowItem<T>(
            key: widget.itemKey(item.item),
            offset: item.offset,
            onBuilt: _onRowBuilt,
            onUnbuilt: _onRowUnbuilt,
            child: widget.itemBuilder(context, item.item),
          );
        },
      ),
    );
  }
}
