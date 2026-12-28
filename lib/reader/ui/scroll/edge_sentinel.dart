import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

enum WindowEdge { leading, trailing }

/// Pixel distance from the viewport edge at which a loaded content edge is
/// considered close enough to request another chapter.
double edgeLoadThreshold(double viewportMainAxisExtent) =>
    math.max(viewportMainAxisExtent * 1.5, 600.0);

/// Gap between the viewport's visible region and the content edge, in the
/// scroll view's content coordinates: [viewportPixels] is the current scroll
/// offset and [precedingScrollExtent] the distance from the `center:` sliver
/// to the edge. Negative when the edge is already visible.
double edgeGapToViewport({
  required WindowEdge edge,
  required double viewportPixels,
  required double precedingScrollExtent,
  required double viewportMainAxisExtent,
}) => switch (edge) {
  // The leading edge sits `precedingScrollExtent` above the zero offset.
  WindowEdge.leading => viewportPixels + precedingScrollExtent,
  // The trailing edge sits `precedingScrollExtent` below the zero offset.
  WindowEdge.trailing =>
    precedingScrollExtent - viewportPixels - viewportMainAxisExtent,
};

bool isEdgeNearViewport(double gap, double viewportMainAxisExtent) =>
    gap <= edgeLoadThreshold(viewportMainAxisExtent);

/// A zero-extent sliver at one end of the loaded content that reports when it
/// lies within the load threshold of the viewport.
///
/// The report fires from layout, so coverage no longer depends on scroll
/// listeners being wired to every state change. [onNearViewport] must defer
/// any work that touches the tree until after the current frame.
class EdgeSentinelSliver extends LeafRenderObjectWidget {
  const EdgeSentinelSliver({
    super.key,
    required this.edge,
    required this.onNearViewport,
  });

  final WindowEdge edge;
  final void Function(WindowEdge edge) onNearViewport;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderEdgeSentinel(edge: edge, onNearViewport: onNearViewport);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderEdgeSentinel renderObject,
  ) {
    renderObject
      ..edge = edge
      ..onNearViewport = onNearViewport;
  }
}

class RenderEdgeSentinel extends RenderSliver {
  RenderEdgeSentinel({required WindowEdge edge, required this.onNearViewport})
    : _edge = edge;

  WindowEdge _edge;

  set edge(WindowEdge value) {
    if (_edge == value) return;
    _edge = value;
    markNeedsLayout();
  }

  void Function(WindowEdge edge) onNearViewport;

  /// The gap reported by the last notification, so a resting viewport does
  /// not re-report every frame. Cleared whenever the edge is far.
  double? _reportedGap;

  ViewportOffset? _viewportOffset;

  @override
  void performLayout() {
    final constraints = this.constraints;
    geometry = SliverGeometry(
      scrollExtent: 0,
      paintExtent: 0,
      maxPaintExtent: 0,
    );

    final viewport = RenderAbstractViewport.of(this);
    if (viewport is! RenderViewportBase) return;
    _trackViewportOffset(viewport.offset);

    final gap = edgeGapToViewport(
      edge: _edge,
      viewportPixels: viewport.offset.pixels,
      precedingScrollExtent: constraints.precedingScrollExtent,
      viewportMainAxisExtent: constraints.viewportMainAxisExtent,
    );
    if (!isEdgeNearViewport(gap, constraints.viewportMainAxisExtent)) {
      _reportedGap = null;
      return;
    }
    if (gap == _reportedGap) return;
    _reportedGap = gap;
    onNearViewport(_edge);
  }

  /// The clamped sliver constraints can be identical across scroll offsets,
  /// which would skip this sliver's layout, so the offset itself must keep it
  /// dirty while the viewport moves.
  void _trackViewportOffset(ViewportOffset offset) {
    if (identical(_viewportOffset, offset)) return;
    _viewportOffset?.removeListener(_viewportOffsetChanged);
    _viewportOffset = offset;
    offset.addListener(_viewportOffsetChanged);
  }

  void _viewportOffsetChanged() {
    if (attached) markNeedsLayout();
  }

  @override
  void dispose() {
    _viewportOffset?.removeListener(_viewportOffsetChanged);
    _viewportOffset = null;
    super.dispose();
  }
}
