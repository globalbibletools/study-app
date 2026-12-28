# Sentinel-Driven Window Coverage

- Date: 2026-12-30
- Status: In Review
- Supersedes: None
- Superseded By: None
- Related: [Edge-Triggered Chapter Window](2026-12-29-edge-triggered-chapter-window.md),
  [Reactivity Patterns](2026-11-18-reactivity-patterns.md),
  [Recreated Window View Models](2026-12-28-recreated-window-view-models.md)

# Context

The edge-triggered window asked the widget to decide *when* to load, but the
decision was imperative: `ChapterWindowScrollView` ran
`_ensureWindowCoversViewport` from five call sites (initial frame, scroll,
layout settled, window change with restore, window change empty-to-loaded).
Missing a site silently stopped extension on some path, and the "when" policy
was verifiable only through widget tests. Two more costs had accumulated:

- `ReaderViewModel._applyPosition` called `notifyListeners()` on every
  accepted scroll tick, rebuilding both panels' `ListenableBuilder` wrappers
  per tick even though only the follower scroll views consume position.
- `ChapterWindowScrollViewState` mixed four concerns (coverage, sync layout
  measurement, leader/follower alignment, anchor capture/restore) over ~10
  shared mutable fields.

# Decisions

**Coverage is a layout-time consequence, not a call-site obligation.**
`EdgeSentinelSliver` (lib/reader/ui/scroll/edge_sentinel.dart) is a
zero-extent sliver at each end of the loaded content. During layout it
computes the pixel gap between the viewport's visible region and its edge
(`viewport.offset.pixels` plus its `precedingScrollExtent`) and reports when
the gap is within `max(viewport * 1.5, 600)`. The report schedules a
post-frame extension of that edge; the view model's idempotent
`extendLeading`/`extendTrailing` absorb repeats. Initial layout, scrolls,
window changes, evictions, and viewport resizes all re-run sliver layout, so
no other trigger is needed.

The sentinel's clamped `SliverConstraints` do not change with every scroll
offset (trailing slivers clamp their scroll offset to zero), so the sentinel
listens to the viewport's `ViewportOffset` and re-marks itself dirty; the gap
dedup (`_reportedGap`) keeps a resting viewport from re-reporting.

**The scroll view state is decomposed into testable collaborators.**
`ChapterWindowAnchor` (pin choice, pixel-move classification, pending
anchor) and `ChapterWindowLayout` (sliver keys, geometries, cached
`SyncLayout`) are plain classes with their own unit tests; the state class
is wiring. The previously dead center-key fallbacks (the `desired`/middle
branches of `_chooseCenterKey`, unreachable because the first branch always
matched) are removed; pin resolution is: keep the pin while loaded, otherwise
pin the leading chapter.

**Position moves to a `ValueNotifier`; the reader notifies only on
structure.** `ReaderScrollSync` exposes
`ValueListenable<ReaderPositionUpdate?>` carrying position, display
reference, and the animated/seek flags; `ReaderViewModel` no longer notifies
its `ChangeNotifier` from `_applyPosition`. The follower scroll views and the
app bar subscribe to the position listenable; panels keep listening to the
reader, which now fires only for structural changes (bible switch, window
recreation, parallel setting, text direction). This applies the documented
frame-rate escape hatch from
[Reactivity Patterns](2026-11-18-reactivity-patterns.md) rather than
introducing a new pattern.

**Sync layout invalidation is targeted.** The cache goes stale on key
changes, geometry changes, and scroll; edge boxes and scripture-end padding
never move existing chapters (a `center:`-anchored insert at either end
extends the scroll range without shifting anything), so toggling them keeps
the cache.

**Window view model cleanups.** `scrollState` is renamed to
`currentChapter`, saying what it is (chapter granularity, verse 1) instead
of implying a scroll mirror. The `ensure` seed-dedup condition is extracted
as `_seedTargets`. `dispose` no longer defers `super.dispose()` behind the
serial queue drain: the cancelled window token plus the `_disposed` checks on
every completion path already make a post-dispose notify impossible (guarded
by a test).

# Implementation Notes

- Anchor capture still measures the leader from the pre-change layout; with
  the collaborator split it runs before `ChapterWindowLayout.syncKeys`
  mutates the key registry, matching the pre-refactor behavior.
- `didUpdateWidget` window swaps recreate `ChapterWindowLayout` and drop the
  pin. Recreated windows always start empty, so no surviving sliver keys are
  lost; a same-source window swap behaves as before (fresh seed).
- `ReaderScrollSync` no longer extends `Listenable`; the protocol is the
  position listenable plus active-source tracking and reporting.
- The leading sentinel fires on every gap change while near, which is one
  idempotent no-op per frame while an edge load is in flight — the same cost
  as the old post-frame coverage check, without the call-site fan-in.

# Alternatives

**Keep the imperative coverage checks.** Rejected: the call-site contract is
the fragile part; every new code path (new notification source, new panel
arrangement) must remember to re-check coverage.

**Coverage checks driven from the scroll position's min/max extents.** That
is what the old code read. Rejected inside the sentinel: those extents are
one layout pass stale during child layout, whereas `offset.pixels` and
`precedingScrollExtent` are current, which matters right after a window
change inserts content.

**Split `ChapterWindowViewModel` per-field into `ValueNotifier`s.** Not
needed: window state changes at load frequency, not frame frequency, so the
`ChangeNotifier` default from [Reactivity
Patterns](2026-11-18-reactivity-patterns.md) still fits.

# References

- [Edge-Triggered Chapter Window](2026-12-29-edge-triggered-chapter-window.md)
- [Reactivity Patterns](2026-11-18-reactivity-patterns.md)
- [Recreated Window View Models](2026-12-28-recreated-window-view-models.md)
