# Edge-Triggered Chapter Window

- Date: 2026-12-29
- Status: In Review
- Supersedes: None
- Superseded By: None
- Related: [Recreated Window View Models](2026-12-28-recreated-window-view-models.md),
  [Reactivity Patterns](2026-11-18-reactivity-patterns.md),
  [Cancel and Replace](2026-11-18-cancel-and-replace.md)

# Context

`ChapterWindowViewModel` used to manufacture a desired chapter window: a fixed
radius around a continuously tracked center chapter. The scroll view streamed
every chapter crossing back into the view model, which re-derived the window,
cancelled all in-flight loads, reset edge states, evicted out-of-window
chapters, notified, and forced the widget to diff keys, capture and restore an
anchor, and schedule a visual update. That loop ran on nearly every chapter
crossing while the user was scrolling.

The root cause was that *when to load* was answered from chapter counts around
a tracked center, even though it is a geometry question (scroll offset,
viewport size, measured content extents) that only the widget can answer.
`windowRadius` also conflated how far to load ahead with how far to retain
behind the current chapter.

# Decisions

**The widget decides *when* to load.** `ChapterWindowScrollView` checks scroll
proximity to the leading and trailing edges of loaded content (within
`max(viewport * 1.5, 600)` pixels) and asks the view model to extend that edge.
It reports chapter crossings with `ensure(reference)` and keeps its center pin
stable as long as the pinned chapter remains loaded. Anchor capture/restore is
scoped to structural changes that can move pixels: removal of the pinned
chapter or any chapter before it. Trailing inserts/evictions and leading
inserts are offset-neutral under `center:` anchoring and skip the post-frame
anchor work.

**The view model decides *what* and *how*.** `ChapterWindowViewModel` is an
extendable contiguous range. Its constructor seeds only the initial chapter.
`ensure(ref)` is the cheap in-range path (update center, evict beyond
`evictionRadius`, notify only if something was evicted) or the rare reset path
for out-of-range targets (cancel in-flight loads with a fresh token, clear
failures and edge states, and re-seed at the target). `extendLeading` and
`extendTrailing` are idempotent and serialized through the existing queue;
`retry` re-enqueues failed seed or edge loads only. Resource acquisition stays
in the view model's `loadChapter` implementations.

`windowRadius` is replaced by `evictionRadius` (default 3). Loading distance is
no longer a view-model parameter; it is the widget's pixel threshold.

This supersedes the window-manufacture premise of
[Recreated Window View Models](2026-12-28-recreated-window-view-models.md), but
leaves its recreate-on-source-change behavior intact: windows are still bound
to one source for their lifetime and recreated lazily by `ReaderViewModel`.

# Implementation Notes

- Offset stability contract: trailing inserts/evictions and leading inserts
  are pixel-neutral under `center:` anchoring. Only leading eviction that
  removes the pin or chapters before it triggers anchor capture/restore.
- Verse-level scrolling sync (`SyncLayout`, `ReaderScrollSync`, the
  leader/follower protocol, `verse_sync_layout.dart`) is unchanged.
- `ChapterWindowScrollView` still uses `center:` anchoring with one sliver per
  chapter and keeps the seed spinner/error and 200-pixel edge loading/error
  boxes.
- The edge check is also run after initial layout so a one-chapter seed (which
  leaves the viewport near both edges) starts extending without waiting for a
  scroll event.
- `ensure` treats an already loading or failed seed for the same target as a
  no-op, so initial/follower synchronization does not cancel and restart the
  seed; `retry` remains the way out of a failed seed.
- Edge state is notified when it enters loading as well as on completion or
  failure, so the edge spinner can render during a slow load.

# Alternatives

**Keep the manufactured window and simplify the sync.** Rejected: the
cancel-and-restart churn on every crossing is inherent to tracking a center
and diffing a desired list.

**Fully lazy sliver with estimated extents.** Rejected: bidirectional infinite
scroll with leading growth before offset 0 requires substantially more code
and subtlety for little gain at chapter granularity.

**Let the widget own loaded state.** Rejected: resource acquisition,
serialization, failure handling, and eviction policy belong in the view model,
and the reader needs to push positions into a window it does not render (the
follower's window).

# References

- [Edge-Triggered Chapter Window plan](../plans/edge-triggered-chapter-window.md)
- [Recreated Window View Models](2026-12-28-recreated-window-view-models.md)
- [Cancel-and-Replace Cancellation](2026-11-18-cancel-and-replace.md)
- [Reactivity Patterns](2026-11-18-reactivity-patterns.md)
