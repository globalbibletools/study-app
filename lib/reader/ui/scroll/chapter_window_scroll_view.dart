import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/design/elements/Spinner.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/reader/scroll_sync_model.dart';
import 'package:gbt/reader/ui/scroll/chapter_window_anchor.dart';
import 'package:gbt/reader/ui/scroll/chapter_window_layout.dart';
import 'package:gbt/reader/ui/scroll/edge_sentinel.dart';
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
  late ChapterWindowLayout _layout;
  final _anchor = ChapterWindowAnchor();
  final _nearEdges = <WindowEdge>{};
  bool _edgeExtensionScheduled = false;
  bool _aligningExternally = false;
  int? _lastVisibleBookId;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
    _layout = ChapterWindowLayout(sourceId: widget.window.sourceId);
    widget.window.addListener(_onWindowChanged);
    widget.reader.positionListenable.addListener(_onPositionUpdate);
    widget.controller?._attach(this);
    _syncWindowKeys(captureAnchor: false);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onPositionUpdate();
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
      _layout = ChapterWindowLayout(sourceId: widget.window.sourceId);
      _anchor
        ..pin = null
        ..pending = null;
      _syncWindowKeys(captureAnchor: false);
    }
    if (widget.reader != oldWidget.reader) {
      oldWidget.reader.positionListenable.removeListener(_onPositionUpdate);
      widget.reader.positionListenable.addListener(_onPositionUpdate);
    }
    if (!widget.scrollingEnabled &&
        oldWidget.scrollingEnabled &&
        widget.reader.isSourceActive(_panelId)) {
      widget.reader.clearActiveSource();
    }
  }

  void _onWindowChanged() {
    if (!mounted) return;
    final keysChanged = _syncWindowKeys(captureAnchor: true);
    setState(() {});
    if (!keysChanged) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _onPositionUpdate();
      _restorePendingAnchor();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool _syncWindowKeys({required bool captureAnchor}) {
    final window = widget.window;
    final oldKeys = _layout.displayedKeys;
    final nextKeys = [for (final chapter in window.chapters) chapter.key];
    final nextSet = nextKeys.toSet();
    if (captureAnchor &&
        oldKeys.isNotEmpty &&
        _anchor.removesPinnedOrEarlier(oldKeys, nextSet)) {
      _anchor.pending = null;
      _layout.invalidate();
      final top = _currentLeader();
      if (top != null) _anchor.pending = top.position;
    }
    final keysChanged = _layout.syncKeys(nextKeys);
    if (!keysChanged) return false;
    _anchor.pin = _anchor.resolvePin(nextKeys, nextSet);
    return true;
  }

  SyncLayout? _buildLayout() => _layout.buildSyncLayout(
    _scrollController,
    trailingExtent: _isAtEndOfScripture ? _scriptureEndPadding : 0,
  );

  bool get _isAtEndOfScripture {
    final keys = _layout.displayedKeys;
    if (keys.isEmpty) return false;
    final last = keys.last;
    return widget.window.isLastChapter(last.bookId, last.chapter);
  }

  int? _bookIdAtOffset(double absoluteOffset) {
    final layout = _buildLayout();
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
    final layout = _buildLayout();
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

  void _onEdgeNear(WindowEdge edge) {
    if (!mounted) return;
    _nearEdges.add(edge);
    if (_edgeExtensionScheduled) return;
    _edgeExtensionScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _edgeExtensionScheduled = false;
      if (!mounted) {
        _nearEdges.clear();
        return;
      }
      final edges = _nearEdges.toList();
      _nearEdges.clear();
      if (edges.contains(WindowEdge.leading)) widget.window.extendLeading();
      if (edges.contains(WindowEdge.trailing)) widget.window.extendTrailing();
    });
  }

  void _onScroll() {
    if (!mounted) return;
    _layout.invalidate();
    _updateVisibleBook();
    if (_aligningExternally || _anchor.pending != null) return;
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

  void _onPositionUpdate() {
    if (!mounted) return;
    if (widget.reader.isSourceActive(_panelId)) return;

    final update = widget.reader.positionListenable.value;
    if (update == null) return;
    final position = update.position;

    final targetRef = _referenceForPosition(position);
    if (targetRef != null && !_layout.containsChapter(targetRef)) {
      widget.window.ensure(targetRef);
      return;
    }

    if (!_scrollController.hasClients) return;
    _anchor.pending = null;

    final layout = _buildLayout();
    if (layout == null) return;

    var targetPixels = layout.resolvePosition(position);
    if (targetPixels != null &&
        update.isSeek &&
        (position.from.ref?.verse ?? 1) > 1) {
      targetPixels -= _topScrollOffset;
    }

    _alignTo(targetPixels, animated: update.animated);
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
    final anchor = _anchor.pending;
    if (anchor == null || !mounted || !_scrollController.hasClients) return;
    final anchorRef = _referenceForPosition(anchor);
    if (anchorRef != null && !_layout.containsChapter(anchorRef)) {
      _anchor.pending = null;
      return;
    }

    final layout = _buildLayout();
    if (layout == null) return;
    final target = layout.resolvePosition(anchor);
    if (target == null) return;

    _anchor.pending = null;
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
      _layout.recordGeometry(
        _layout.keyForReference(
          Reference(
            bookId: notification.bookId,
            chapter: notification.chapter,
            verse: 1,
          ),
        ),
        notification.geometry,
      );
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
      if (notification is SizeChangedLayoutNotification) _layout.invalidate();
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
      _onPositionUpdate();
      _restorePendingAnchor();
    }
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    widget.window.removeListener(_onWindowChanged);
    widget.reader.positionListenable.removeListener(_onPositionUpdate);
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

    final pin = _anchor.pin;
    final slivers = <Widget>[
      EdgeSentinelSliver(edge: WindowEdge.leading, onNearViewport: _onEdgeNear),
      if (!leadingState.isIdle)
        SliverToBoxAdapter(child: _buildEdgeState(context, leadingState)),
      for (final chapter in chapters)
        SliverToBoxAdapter(
          key: _layout.keyFor(chapter.key),
          child: widget.chapterBuilder(context, chapter),
        ),
      if (!trailingState.isIdle)
        SliverToBoxAdapter(child: _buildEdgeState(context, trailingState)),
      if (_isAtEndOfScripture)
        const SliverToBoxAdapter(child: SizedBox(height: _scriptureEndPadding)),
      EdgeSentinelSliver(
        edge: WindowEdge.trailing,
        onNearViewport: _onEdgeNear,
      ),
    ];

    return NotificationListener<Notification>(
      onNotification: _onScrollNotification,
      child: CustomScrollView(
        controller: _scrollController,
        physics: widget.scrollingEnabled
            ? widget.physics
            : const NeverScrollableScrollPhysics(),
        center: pin == null ? null : _layout.keyFor(pin),
        slivers: slivers,
      ),
    );
  }
}
