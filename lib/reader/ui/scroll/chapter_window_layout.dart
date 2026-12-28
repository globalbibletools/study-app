import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/reader/ui/scroll/verse_sync_layout.dart';

/// Owns the displayed chapter keys, their sliver keys and measured
/// geometries, and the cached [SyncLayout] built from them.
///
/// Invalidation is targeted: the cache only goes stale when the displayed
/// keys change, a chapter's geometry changes, or the scroll offset moves.
/// Edge boxes and scripture-end padding never move existing chapters (under
/// `center:` anchoring an insert at either end extends the scroll range
/// without shifting anything), so toggling them keeps the cache.
class ChapterWindowLayout {
  ChapterWindowLayout({required this.sourceId});

  final String sourceId;

  final Map<ChapterWindowKey, GlobalKey> _chapterKeys = {};
  final Map<ChapterWindowKey, ChapterGeometry?> _chapterGeometries = {};
  List<ChapterWindowKey> _displayedKeys = const [];
  SyncLayout? _cachedLayout;
  bool _layoutDirty = true;

  List<ChapterWindowKey> get displayedKeys => _displayedKeys;

  GlobalKey? keyFor(ChapterWindowKey key) => _chapterKeys[key];

  ChapterWindowKey keyForReference(Reference reference) => ChapterWindowKey(
    sourceId: sourceId,
    bookId: reference.bookId,
    chapter: reference.chapter,
  );

  bool containsChapter(Reference reference) =>
      _displayedKeys.contains(keyForReference(reference));

  void recordGeometry(ChapterWindowKey key, ChapterGeometry? geometry) {
    if (!_chapterKeys.containsKey(key)) return;
    _chapterGeometries[key] = geometry;
    _layoutDirty = true;
  }

  void invalidate() => _layoutDirty = true;

  /// Syncs the displayed chapters from the window. Returns whether the
  /// displayed keys changed.
  bool syncKeys(List<ChapterWindowKey> nextKeys) {
    if (listEquals(nextKeys, _displayedKeys)) return false;

    final nextSet = nextKeys.toSet();
    _chapterKeys.removeWhere((key, _) => !nextSet.contains(key));
    _chapterGeometries.removeWhere((key, _) => !nextSet.contains(key));
    for (final key in nextKeys) {
      _chapterKeys.putIfAbsent(key, GlobalKey.new);
    }
    _displayedKeys = List.unmodifiable(nextKeys);
    _layoutDirty = true;
    return true;
  }

  /// The scroll offset and height of a displayed chapter, or null when its
  /// sliver is not attached.
  ({double top, double height})? sliceFor(ChapterWindowKey key) {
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

  SyncLayout? buildSyncLayout(
    ScrollController scrollController, {
    required double trailingExtent,
  }) {
    if (!_layoutDirty) return _cachedLayout;
    if (!scrollController.hasClients || _displayedKeys.isEmpty) return null;

    final snapshots = <ChapterLayoutSnapshot>[];
    for (final key in _displayedKeys) {
      final slice = sliceFor(key);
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

    _cachedLayout = SyncLayout(snapshots, trailingExtent: trailingExtent);
    _layoutDirty = false;
    return _cachedLayout;
  }
}
