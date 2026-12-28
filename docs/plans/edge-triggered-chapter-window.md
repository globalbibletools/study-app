# Edge-Triggered Chapter Window

- Date: 2026-12-29
- Status: Implemented
- Related: [Recreated Window View Models](../decisions/2026-12-28-recreated-window-view-models.md),
  [Reactivity Patterns](../decisions/2026-11-18-reactivity-patterns.md),
  [Cancel and Replace](../decisions/2026-11-18-cancel-and-replace.md)

# Context

The reader scrolls infinitely through scripture across two synced panels
(bible text, Hebrew/Greek interlinear). `ChapterWindowViewModel` currently
manufactures a *desired window* of chapters — a fixed radius around a
continuously tracked "center chapter" — and the scroll view syncs that window
back into its sliver list. The center is streamed from the widget on every
chapter crossing; the VM then re-derives the window, cancels all in-flight
loads, resets edge states, evicts, and notifies; the widget diffs keys,
captures an anchor, restores scroll position post-frame, and forces a visual
update. This loop runs on nearly every chapter crossing, exactly while the
user is scrolling.

The costs:

- Two parallel state machines (`_desiredKeys`/`_chapters`/slots in the VM vs
  `_displayedKeys`/`_chapterKeys`/`_centerKey` in the widget) that must agree.
- Loads that were still valid get cancelled and re-enqueued whenever the
  center moves by one chapter.
- The general anchor capture/restore path in the widget runs for *every*
  structural window change, although most changes cannot move pixels (see
  [Offset stability](#offset-stability)).
- `windowRadius` conflates two concerns: how far ahead to load versus how far
  to keep before evicting.

The root cause is that *when to load* is decided from chapter counts around a
tracked center, when it is fundamentally a geometry question that only the
widget can answer (scroll offset, viewport size, measured content extents).

# Decision

Split the responsibilities:

- The **widget** decides *when* to load, from geometry: when the viewport
  comes within a threshold of the leading or trailing edge of loaded content,
  it asks the VM to extend that edge. This is the standard infinite-list
  pattern.
- The **view model** decides *what* and *how*: it owns the loaded range, the
  load machinery (serialization, cancellation, failures, retry), resource
  acquisition, and the eviction policy. It stops manufacturing a desired
  window; it becomes an *extendable range*.

The VM never learns about pixels, the widget never learns about resources.

# Goals

- Loader logic stays in the view model (resource acquisition via
  `ResourceService`, serialized loads, cancellation, retry).
- Only a window of chapters is loaded and built; chapters far from the
  current position are evicted.
- Verse-level scroll sync across panels continues to work unchanged
  (`SyncLayout`, `ReaderScrollSync`, leader/follower protocol are untouched).
- Less code in both the VM and the scroll view, and near-zero work per
  chapter crossing.

# Non-goals

- No custom `RenderSliver` / lazy sliver protocol work. The
  `center:`-anchored `CustomScrollView` with one sliver per chapter stays.
- No changes to `verse_sync_layout.dart`, the sync protocol, or the panel
  widgets' public APIs (`BibleWindowPanel`, `HebrewGreekPanel` keep their
  current constructor signatures).
- No changes to the reading-plan or audio features.

# Target design

## View model: `lib/reader/chapter_window_view_model.dart`

The VM keeps `ChapterWindowKey`, `LoadedChapter<C>`, `WindowEdgeState`
(idle/loading/error), the `SerialQueue`, `CancellationToken` per reset, the
failure map, and the abstract `loadChapter`. It drops `_deriveDesiredWindow`,
`_chaptersAround`, `_desiredKeys`, `_direction`, `_previousCenter`, and the
`_LoadSlot.seed/leading/trailing` scheduling taxonomy.

New public surface:

```dart
ChapterWindowViewModel({
  required String sourceId,
  required Reference initialReference,
  this.evictionRadius = 3,
});

List<LoadedChapter<C>> get chapters;        // unmodifiable, contiguous
WindowEdgeState get seedState;              // reset/initial load only
WindowEdgeState get leadingState;
WindowEdgeState get trailingState;
Reference get scrollState;                  // current chapter, verse 1
bool isLastChapter(int bookId, int chapter);
Future<void> get idle;

void ensure(Reference ref);
void extendLeading();
void extendTrailing();
void retry();
```

Semantics:

- **Constructor** seeds by running `ensure(initialReference)` — no eager
  neighbor loads. Neighbors arrive when the widget's edge checks fire after
  the first layout (a one-chapter list leaves the viewport near both edges).
- **`ensure(ref)`** is the single entry point for "ref is now the current
  chapter; make sure it is loaded":
  - Validate the reference (existing `_isValidChapter` logic); ignore
    invalid ones.
  - If `ref` is within the loaded range (between the first and last loaded
    keys): set the current chapter, run eviction, notify **only if something
    was evicted**. No loads are triggered. This is the cheap path taken on
    every chapter crossing and by the reader pushing the leader's position
    into the follower's window.
  - Otherwise (list empty, or ref outside the range — jumps, follower far
    behind): reset. Cancel in-flight loads via a fresh token, clear failures
    and edge states, clear the chapter list, set current chapter to `ref`,
    enqueue the seed load of `ref`, notify. Do not attempt to retain
    previously loaded chapters across a reset; gaps in a contiguous list are
    not allowed and the reset path is rare.
- **`extendLeading()` / `extendTrailing()`** are idempotent: no-op if that
  edge is already loading, errored (retry is the way out), or at the
  start/end of scripture (`_bibleNavigation.getPreviousChapter` /
  `getNextChapter` returning null; reuse `isLastChapter` where handy).
  Otherwise enqueue the next chapter before the first / after the last
  loaded key, mark the edge loading, and on completion prepend/append,
  set the edge idle, notify. Direction-aware load ordering is unnecessary:
  each edge extends only when the viewport is near it.
- **Eviction** runs inside `ensure` (and only there): drop loaded chapters
  more than `evictionRadius` from the current chapter, trimming only from
  the list's ends so the list stays contiguous. Trailing trims are cheap for
  the widget; leading trims require the pin re-pin (see below) and should be
  batched into one notify.
- **`retry()`** re-enqueues failed loads only (failed seed → re-seed; failed
  edge → re-extend), reusing the existing failure-map semantics.

`windowRadius` is replaced by `evictionRadius`. Loading distance is no longer
a VM parameter; it is the widget's pixel threshold.

`BibleWindowViewModel` and `HebrewGreekWindowViewModel`
(`lib/reader/bible_window_view_model.dart`,
`lib/reader/hebrew_greek_window_view_model.dart`) change only their
constructor parameters and keep `loadChapter` exactly as is, including the
acquire-and-retry flow in `BibleWindowViewModel._fetchChapter`.

## Widget: `lib/reader/ui/scroll/chapter_window_scroll_view.dart`

**Edge checks.** Add a single helper called from `_onScroll`, from the
post-frame callback in `_onWindowChanged`, and from `_onLayoutSettled`
(extents change whenever a chapter loads or relayouts, so re-checking after
settle is what chains extension while the viewport is still near an edge):

```dart
void _ensureWindowCoversViewport() {
  if (!_scrollController.hasClients) return;
  final position = _scrollController.position;
  final threshold = math.max(position.viewportDimension * 1.5, 600);
  if (position.offset - position.minScrollExtent < threshold) {
    widget.window.extendLeading();
  }
  if (position.maxScrollExtent - position.offset < threshold) {
    widget.window.extendTrailing();
  }
}
```

The extends are idempotent, so calling this during follower alignment or
repeatedly per scroll tick is harmless. With `center:` anchoring,
`minScrollExtent` is negative and grows as leading chapters load; the check
works unchanged.

**Replace `updateScrollState` calls with `ensure`.** In `_onScroll`, the
chapter-crossing report becomes `widget.window.ensure(reference)` — the cheap
in-range path, which only updates the eviction center. In `_onReaderChanged`,
the follower path "target chapter not in `_displayedKeys`" becomes
`widget.window.ensure(targetRef)` — the reset path.

**Stable center pin.** `_centerKey` currently chases
`window.scrollState`, re-pinning `center:` on every crossing, which is why
the anchor restore runs constantly. Change `_syncWindowKeys` to keep the
existing pin whenever it is still present in the new key list; only when the
pin was removed (leading eviction) choose a new pin — the new leading-most
key, falling back to `scrollState`'s key, then the middle key, as today.

**Scoped pixel-stability work.** The `_pendingAnchor` capture/restore and
post-frame dance must run only for structural changes that can actually move
pixels: removals of the pinned chapter or any chapter before it. Pure
trailing inserts/evictions and leading inserts are offset-neutral under
`center:` anchoring and must skip capture/restore entirely — no post-frame
callback, no `ensureVisualUpdate`. Compute the condition from the old
`_displayedKeys` order: any removed key whose old index was ≤ the old pin's
index. (An optional improvement, not required: replace capture/restore for
this case with a deterministic offset correction computed from the removed
leading slivers' measured extents. The required behavior is that content in
view stays visually fixed.)

**Edge/seed UI unchanged.** The existing seed spinner/error for an empty
list and the 200-px leading/trailing edge boxes (spinner while loading,
retry on error) stay as they are.

## Reader view model: `lib/reader/reader_view_model.dart`

`_applyPosition` currently pushes `updateScrollState(scrollReference)` into
both windows. Replace with `ensure(scrollReference)`. For the leader's
window this takes the cheap in-range path; for the follower it resets when
the leader has scrolled somewhere the follower does not have. Nothing else
in the reader changes: `_windowInitialReference()`, the recreate-on-
source-change behavior from
[Recreated Window View Models](../decisions/2026-12-28-recreated-window-view-models.md),
and the whole `ReaderScrollSync` protocol are untouched.

# Offset stability

Which window mutations can move pixels under `center:` anchoring, where
offset 0 is the leading edge of the pinned sliver:

| Mutation | Pixels move? | Widget work |
|---|---|---|
| Insert chapter after pin (trailing extend) | no | none |
| Evict chapter after pin (trailing eviction) | no | none |
| Insert chapter before pin (leading extend) | no | none |
| Evict the pin or chapters before it (leading eviction) | yes | restore/correct once |

This table is the contract between the VM's eviction policy and the widget's
stability handling. A widget test should pin it (see Test plan).

# File-by-file change list

| File | Change |
|---|---|
| `lib/reader/chapter_window_view_model.dart` | Rewrite as extendable range per above; keep keys/states/queue/tokens/failures |
| `lib/reader/bible_window_view_model.dart` | Constructor param rename; `loadChapter` unchanged |
| `lib/reader/hebrew_greek_window_view_model.dart` | Same |
| `lib/reader/ui/scroll/chapter_window_scroll_view.dart` | Edge checks, `ensure` calls, stable pin, scoped capture/restore |
| `lib/reader/reader_view_model.dart` | `_applyPosition` uses `ensure`; nothing else |
| `test/reader/bible_window_view_model_test.dart` | Rewrite around ensure/extend (see Test plan) |
| `test/reader/hebrew_greek_window_view_model_test.dart` | Same |
| `test/reader/reader_view_model_test.dart` | Update window-interaction assertions to `ensure` |
| `test/reader/ui/scroll/` + `test/reader/ui/reader_panels_window_test.dart` | New widget tests; existing sync tests must keep passing |
| `docs/decisions/` | New decision record (see Deliverables) |

# Test plan

**VM tests (rewrite).** The existing tests pin window-sliding semantics
("window slides as the scroll state advances", "prefetches ahead of the
scroll direction") and get rewritten around the new API:

- Constructor seeds exactly the initial chapter; `seedState.isLoading` →
  `chapters == [initial]` after `idle`.
- `extendTrailing` appends the next chapter (and crosses book boundaries via
  `BibleNavigation`); `extendLeading` prepends the previous.
- Idempotence: extending while that edge is loading is a no-op; extending at
  the end/start of scripture is a no-op that stays idle.
- `ensure` in-range: updates eviction center, evicts beyond `evictionRadius`
  contiguously, notifies only when something was evicted (assert no
  listener call otherwise).
- `ensure` out-of-range: cancels in-flight loads, resets, seeds at the
  target.
- Load failure: edge enters error with the failing key; `retry` re-enqueues
  and succeeds; seed failure shows in `seedState` and retry recovers.
- Out-of-range references are ignored (existing behavior).

**Widget tests (new, in `test/reader/ui/scroll/`).**

- Scrolling within a threshold of the trailing edge triggers
  `extendTrailing` (assert the VM's chapters grow); same for leading.
- Pixel stability: after a trailing insert and after a trailing eviction,
  the visible content offset is unchanged (no capture/restore ran). After a
  leading eviction that removes the pin, content in view stays fixed.
- Seed path: empty window shows the spinner; failed seed shows retry.

**Existing tests that must keep passing unchanged.**
`test/reader/ui/reader_panels_window_test.dart` (both panels render from
their windows; empty failed window shows a retryable error),
`test/reader/ui/scroll/verse_sync_layout_test.dart`,
`test/reader/reader_view_model_test.dart` (aside from mechanical
`ensure` updates), `test/reader/bible_window_acquisition_test.dart`
(acquire-and-retry flow must survive — it exercises
`BibleWindowViewModel.loadChapter` semantics).

# Acceptance criteria

1. `flutter analyze &&
    dart format --output=none --set-exit-if-changed . &&
    flutter test` passes (the full command from `docs/DEVELOPMENT.md`).
2. No load cancellation or window re-derivation occurs on a chapter
   crossing: an in-range `ensure` performs no loads and notifies only when
   eviction removed something.
3. Leading/trailing extension is triggered by scroll proximity, not by
   chapter-count radius.
4. Verse-level sync between panels works as before (panel tests + manual:
   drag one panel, the other follows at verse granularity).
5. `ChapterWindowViewModel` is materially smaller (~200 lines vs 312) and
   `ChapterWindowScrollView` runs its anchor restore only on
   leading-eviction structural changes.
6. Both panels work through the same `ChapterWindowScrollView` with no
   panel-specific windowing code, as today.

# Deliverables

1. Code changes per the table above.
2. A decision record in `docs/decisions/` (current date,
   `edge-triggered-chapter-window` or similar) capturing the split — widget
   owns *when* (geometry), VM owns *what/how* (resources, eviction) — and
   noting that it supersedes the window-manufacture premise of
   [Recreated Window View Models](../decisions/2026-12-28-recreated-window-view-models.md)
   while leaving that decision's recreate-on-source-change behavior intact.
   Update that older decision's "Superseded By" only if the new record fully
   supersedes it; otherwise link it as related.
3. Update this document's Status to "Implemented" with a short summary of
   deviations, if any.

# Implementation Notes

Implemented as specified. Minor deviations:

- Edge checks read `position.pixels` (the `ScrollPosition` API in this
  Flutter version) rather than the plan's illustrative `position.offset`.
- `ensure` treats an already loading or errored seed for the same target as a
  no-op, so initial widget synchronization does not cancel and restart the
  seed; `retry` remains the way out of a seed failure.
- Edge state notifies on entering loading as well as on completion/failure so
  the existing edge spinner can render during a slow load.
- The edge check also runs after the initial layout (and when the window first
  becomes non-empty) so a one-chapter seed starts extending without waiting
  for a scroll event.
- `test/reader/ui/reader_panels_window_test.dart` assertions were updated from
  the old fixed radius window (`[1, 2, 3]`) to assert contiguous edge-driven
  windows, because its tiny test chapters now legitimately extend further
  than the old radius. `test/reader/reader_view_model_test.dart` registers
  chapter counts for its default reference so seed validation accepts it.

# Alternatives considered

- **Keep the manufactured window, simplify the sync.** Rejected: the churn
  is inherent to continuously tracking a center and diffing a desired list;
  simplifying the sync would not remove the cancel-and-restart per crossing.
- **Fully lazy sliver (custom `RenderSliver`, index-based chapter requests,
  estimated extents).** Rejected: bidirectional infinite scroll in the
  sliver protocol (leading growth before offset 0, extent corrections) is
  substantially more code and subtlety than the explicit-chapter-sliver +
  center-anchor approach, for little gain at chapter granularity.
- **Widget owns loaded state entirely.** Rejected: resource acquisition,
  serialization, and eviction policy are interaction state that belongs in
  the VM per the layer rules, and the reader needs to push positions into
  windows it does not render (the follower's window).
