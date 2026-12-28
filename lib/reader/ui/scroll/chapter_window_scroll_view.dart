import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/design/elements/Spinner.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/reader/scroll_sync_model.dart';
import 'package:gbt/reader/ui/scroll/verse_sync_layout.dart';

const _topScrollOffset = 16.0;
const _alignedEpsilon = 0.5;
const _animatedSeekMinDelta = 1.0;
const _scriptureEndPadding = 300.0;

typedef ChapterWindowBuilder<C> =
    Widget Function(BuildContext context, LoadedChapter<C> chapter);

abstract interface class _ChapterWindowViewportReporter {
  int? getBookIdAtViewportOffset(double viewportY);
}

class ChapterWindowScrollController {
  _ChapterWindowViewportReporter? _reporter;

  int? getBookIdAtViewportOffset(double viewportY) =>
      _reporter?.getBookIdAtViewportOffset(viewportY);

  void _attach(_ChapterWindowViewportReporter reporter) {
    _reporter = reporter;
  }

  void _detach(_ChapterWindowViewportReporter reporter) {
    if (identical(_reporter, reporter)) _reporter = null;
  }
}

class ChapterWindowScrollView<C> extends StatefulWidget {
  const ChapterWindowScrollView({
    super.key,
    required this.window,
    required this.reader,
    required this.chapterBuilder,
    this.controller,
    this.physics,
    this.scrollingEnabled = true,
    this.onVisibleBookChanged,
  });

  final ChapterWindowViewModel<C> window;
  final ReaderScrollSync reader;
  final ChapterWindowScrollController? controller;
  final ChapterWindowBuilder<C> chapterBuilder;
  final ScrollPhysics? physics;
  final bool scrollingEnabled;
  final ValueChanged<int>? onVisibleBookChanged;

  @override
  State<ChapterWindowScrollView<C>> createState() =>
      ChapterWindowScrollViewState<C>();
}

class ChapterWindowScrollViewState<C> extends State<ChapterWindowScrollView<C>>
    implements _ChapterWindowViewportReporter {
  late final ScrollController _scrollController;
  late final Object _panelId = widget.key ?? this;
  final Map<ChapterWindowKey, GlobalKey> _chapterKeys = {};
  final Map<ChapterWindowKey, ChapterGeometry?> _chapterGeometries = {};
  List<ChapterWindowKey> _displayedKeys = const [];
  ChapterWindowKey? _centerKey;
  SyncPosition? _pendingAnchor;
  bool _aligningExternally = false;
  int? _lastVisibleBookId;
  SyncLayout? _cachedLayout;
  bool _layoutDirty = true;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
    widget.window.addListener(_onWindowChanged);
    widget.reader.addListener(_onReaderChanged);
    widget.controller?._attach(this);
    _syncWindowKeys(captureAnchor: false);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _onReaderChanged();
      _ensureWindowCoversViewport();
    });
  }

  @override
  void didUpdateWidget(covariant ChapterWindowScrollView<C> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    if (widget.window != oldWidget.window) {
      oldWidget.window.removeListener(_onWindowChanged);
      widget.window.addListener(_onWindowChanged);
      _syncWindowKeys(captureAnchor: false);
    }
    if (widget.reader != oldWidget.reader) {
      oldWidget.reader.removeListener(_onReaderChanged);
      widget.reader.addListener(_onReaderChanged);
    }
    if (!widget.scrollingEnabled &&
        oldWidget.scrollingEnabled &&
        widget.reader.isSourceActive(_panelId)) {
      widget.reader.clearActiveSource();
    }
  }

  void _onWindowChanged() {
    if (!mounted) return;
    final wasEmpty = _displayedKeys.isEmpty;
    _layoutDirty = true;
    final restore = _syncWindowKeys(captureAnchor: true);
    setState(() {});
    if (restore) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _onReaderChanged();
        _restorePendingAnchor();
        _ensureWindowCoversViewport();
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    } else if (wasEmpty && _displayedKeys.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureWindowCoversViewport();
      });
    }
  }

  bool _syncWindowKeys({required bool captureAnchor}) {
    final nextKeys = [
      for (final chapter in widget.window.chapters) chapter.key,
    ];
    final structural = !listEquals(nextKeys, _displayedKeys);
    if (!structural) return false;
    _layoutDirty = true;

    final oldKeys = _displayedKeys;
    final oldPin = _centerKey;
    final nextSet = nextKeys.toSet();
    final movesPixels = _removesPinnedOrEarlier(oldKeys, oldPin, nextSet);

    if (captureAnchor && movesPixels && oldKeys.isNotEmpty) {
      _pendingAnchor = null;
      final top = _currentLeader();
      if (top != null) _pendingAnchor = top.position;
    }

    _chapterKeys.removeWhere((key, _) => !nextSet.contains(key));
    _chapterGeometries.removeWhere((key, _) => !nextSet.contains(key));
    for (final key in nextKeys) {
      _chapterKeys.putIfAbsent(key, GlobalKey.new);
    }
    _displayedKeys = List.unmodifiable(nextKeys);

    if (_centerKey == null || !nextSet.contains(_centerKey)) {
      _centerKey = _chooseCenterKey(nextKeys, nextSet);
    }
    return movesPixels;
  }

  bool _removesPinnedOrEarlier(
    List<ChapterWindowKey> oldKeys,
    ChapterWindowKey? oldPin,
    Set<ChapterWindowKey> nextSet,
  ) {
    if (oldPin == null) return false;
    final pinIndex = oldKeys.indexOf(oldPin);
    if (pinIndex < 0) return false;
    for (var i = 0; i <= pinIndex; i++) {
      if (!nextSet.contains(oldKeys[i])) return true;
    }
    return false;
  }

  ChapterWindowKey? _chooseCenterKey(
    List<ChapterWindowKey> nextKeys,
    Set<ChapterWindowKey> nextSet,
  ) {
    if (nextKeys.isEmpty) return null;
    if (nextSet.contains(nextKeys.first)) return nextKeys.first;
    final desired = _keyForReference(widget.window.scrollState);
    if (nextSet.contains(desired)) return desired;
    return nextKeys[nextKeys.length ~/ 2];
  }

  ChapterWindowKey _keyForReference(Reference reference) => ChapterWindowKey(
    sourceId: widget.window.sourceId,
    bookId: reference.bookId,
    chapter: reference.chapter,
  );

  bool _containsChapter(Reference reference) =>
      _displayedKeys.contains(_keyForReference(reference));

  ({double top, double height})? _chapterSlice(ChapterWindowKey key) {
    final sliverContext = _chapterKeys[key]?.currentContext;
    if (sliverContext == null) return null;

    final renderObject = sliverContext.findRenderObject();
    if (renderObject is! RenderSliver || !renderObject.attached) return null;
    final geometry = renderObject.geometry;
    if (geometry == null) return null;

    final viewport = RenderAbstractViewport.of(renderObject);
    final top = viewport.getOffsetToReveal(renderObject, 0.0).offset;
    return (top: top, height: geometry.scrollExtent);
  }

  SyncLayout? _buildSyncLayout() {
    if (!_layoutDirty) return _cachedLayout;
    if (!_scrollController.hasClients || _displayedKeys.isEmpty) return null;

    final snapshots = <ChapterLayoutSnapshot>[];
    for (final key in _displayedKeys) {
      final slice = _chapterSlice(key);
      if (slice == null) continue;

      snapshots.add(
        ChapterLayoutSnapshot(
          reference: Reference(
            bookId: key.bookId,
            chapter: key.chapter,
            verse: 1,
          ),
          top: slice.top,
          height: slice.height,
          geometry: _chapterGeometries[key],
        ),
      );
    }

    if (snapshots.isEmpty) return null;

    final trailingExtent = _isAtEndOfScripture ? _scriptureEndPadding : 0.0;
    _cachedLayout = SyncLayout(snapshots, trailingExtent: trailingExtent);
    _layoutDirty = false;
    return _cachedLayout;
  }

  bool get _isAtEndOfScripture {
    if (_displayedKeys.isEmpty) return false;
    final last = _displayedKeys.last;
    return widget.window.isLastChapter(last.bookId, last.chapter);
  }

  int? _bookIdAtOffset(double absoluteOffset) {
    final layout = _buildSyncLayout();
    if (layout == null) return null;
    for (final chapter in layout.chapters) {
      if (absoluteOffset >= chapter.top &&
          absoluteOffset < chapter.top + chapter.height) {
        return chapter.bookId;
      }
    }
    return null;
  }

  @override
  int? getBookIdAtViewportOffset(double viewportY) {
    if (!_scrollController.hasClients) return null;
    return _bookIdAtOffset(_scrollController.offset + viewportY);
  }

  SyncLeaderInfo? _currentLeader() {
    if (!_scrollController.hasClients) return null;
    final layout = _buildSyncLayout();
    if (layout == null) return null;
    return layout.leaderAt(
      _scrollController.offset,
      _scrollController.position.viewportDimension,
    );
  }

  Reference? _referenceForPosition(SyncPosition position) {
    final from = position.from.ref;
    final to = position.to.ref;
    if (from != null && to != null) {
      if (from.bookId == to.bookId && from.chapter == to.chapter) return from;
      return position.t < 0.5 ? from : to;
    }
    return from ?? to;
  }

  void _updateVisibleBook() {
    final callback = widget.onVisibleBookChanged;
    if (callback == null || !_scrollController.hasClients) return;
    final bookId = _bookIdAtOffset(_scrollController.offset);
    if (bookId == null || bookId == _lastVisibleBookId) return;
    _lastVisibleBookId = bookId;
    callback(bookId);
  }

  void _ensureWindowCoversViewport() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final threshold = math.max(position.viewportDimension * 1.5, 600);
    if (position.pixels - position.minScrollExtent < threshold) {
      widget.window.extendLeading();
    }
    if (position.maxScrollExtent - position.pixels < threshold) {
      widget.window.extendTrailing();
    }
  }

  void _onScroll() {
    if (!mounted) return;
    _layoutDirty = true;
    _updateVisibleBook();
    _ensureWindowCoversViewport();
    if (_aligningExternally || _pendingAnchor != null) return;
    final leader = _currentLeader();
    if (leader == null) return;

    final reference = _referenceForPosition(leader.position);
    if (reference != null) {
      widget.window.ensure(reference);
    }

    if (widget.reader.isSourceActive(_panelId)) {
      _reportSyncPosition(leader);
    }
  }

  void _onReaderChanged() {
    if (!mounted) return;
    if (widget.reader.isSourceActive(_panelId)) return;

    final position = widget.reader.position;
    if (position == null) return;

    final targetRef = _referenceForPosition(position);
    if (targetRef != null && !_containsChapter(targetRef)) {
      widget.window.ensure(targetRef);
      return;
    }

    if (!_scrollController.hasClients) return;
    _pendingAnchor = null;

    final layout = _buildSyncLayout();
    if (layout == null) return;

    var targetPixels = layout.resolvePosition(position);
    if (targetPixels != null &&
        widget.reader.lastUpdateIsSeek &&
        (position.from.ref?.verse ?? 1) > 1) {
      targetPixels -= _topScrollOffset;
    }

    _alignTo(targetPixels, animated: widget.reader.lastUpdateAnimated);
  }

  void _alignTo(double? pixels, {required bool animated}) {
    if (pixels == null) return;
    final position = _scrollController.position;
    final clamped = pixels.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    final delta = (_scrollController.offset - clamped).abs();
    if (delta <= _alignedEpsilon) return;

    if (animated && delta > _animatedSeekMinDelta) {
      _aligningExternally = true;
      unawaited(
        _scrollController
            .animateTo(
              clamped,
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeInOut,
            )
            .whenComplete(() => _aligningExternally = false),
      );
    } else {
      _aligningExternally = true;
      try {
        _scrollController.jumpTo(clamped);
      } finally {
        _aligningExternally = false;
      }
    }
  }

  void _restorePendingAnchor() {
    final anchor = _pendingAnchor;
    if (anchor == null || !mounted || !_scrollController.hasClients) return;
    final anchorRef = _referenceForPosition(anchor);
    if (anchorRef != null && !_containsChapter(anchorRef)) {
      _pendingAnchor = null;
      return;
    }

    final layout = _buildSyncLayout();
    if (layout == null) return;
    final target = layout.resolvePosition(anchor);
    if (target == null) return;

    _pendingAnchor = null;
    _alignTo(target, animated: false);
  }

  void _reportSyncPosition(SyncLeaderInfo leader) {
    widget.reader.reportPosition(
      _panelId,
      leader.position,
      display: leader.displayReference,
    );
  }

  bool _onScrollNotification(Notification notification) {
    if (notification is ChapterGeometryChangedNotification) {
      final key = ChapterWindowKey(
        sourceId: widget.window.sourceId,
        bookId: notification.bookId,
        chapter: notification.chapter,
      );
      if (_chapterKeys.containsKey(key)) {
        _chapterGeometries[key] = notification.geometry;
      }
    } else if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null) {
        widget.reader.setActiveSource(_panelId);
      }
    } else if (notification is ScrollEndNotification) {
      if (widget.reader.isSourceActive(_panelId)) {
        widget.reader.clearActiveSource();
      }
    }

    if (notification is SizeChangedLayoutNotification ||
        notification is ChapterGeometryChangedNotification) {
      _layoutDirty = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _onLayoutSettled());
      WidgetsBinding.instance.ensureVisualUpdate();
    }

    return false;
  }

  void _onLayoutSettled() {
    if (!mounted) return;
    if (widget.reader.isSourceActive(_panelId)) {
      _restorePendingAnchor();
      final leader = _currentLeader();
      if (leader != null) _reportSyncPosition(leader);
    } else {
      _onReaderChanged();
      _restorePendingAnchor();
    }
    _ensureWindowCoversViewport();
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    widget.window.removeListener(_onWindowChanged);
    widget.reader.removeListener(_onReaderChanged);
    _scrollController.dispose();
    super.dispose();
  }

  Widget _buildError(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n?.errorLoadingContent ?? 'Error loading content.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        TextButton(
          onPressed: widget.window.retry,
          child: Text(l10n?.retry ?? 'Retry'),
        ),
      ],
    );
  }

  Widget _buildEdgeState(BuildContext context, WindowEdgeState state) =>
      SizedBox(
        height: 200,
        child: Center(
          child: state.isLoading
              ? const Spinner(size: 36)
              : _buildError(context),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final chapters = widget.window.chapters;
    final seedState = widget.window.seedState;
    final leadingState = widget.window.leadingState;
    final trailingState = widget.window.trailingState;

    if (chapters.isEmpty) {
      if (seedState.isLoading) {
        return const Center(child: Spinner(size: 36));
      }
      if (seedState.hasError) {
        return Center(child: _buildError(context));
      }
      return const SizedBox.shrink();
    }

    final slivers = <Widget>[];
    if (!leadingState.isIdle) {
      slivers.add(
        SliverToBoxAdapter(child: _buildEdgeState(context, leadingState)),
      );
    }

    for (final chapter in chapters) {
      final key = chapter.key;
      slivers.add(
        SliverToBoxAdapter(
          key: _chapterKeys[key],
          child: widget.chapterBuilder(context, chapter),
        ),
      );
    }

    if (!trailingState.isIdle) {
      slivers.add(
        SliverToBoxAdapter(child: _buildEdgeState(context, trailingState)),
      );
    }

    if (_isAtEndOfScripture) {
      slivers.add(
        const SliverToBoxAdapter(child: SizedBox(height: _scriptureEndPadding)),
      );
    }

    return NotificationListener<Notification>(
      onNotification: _onScrollNotification,
      child: CustomScrollView(
        controller: _scrollController,
        physics: widget.scrollingEnabled
            ? widget.physics
            : const NeverScrollableScrollPhysics(),
        center: _centerKey == null ? null : _chapterKeys[_centerKey],
        slivers: slivers,
      ),
    );
  }
}
