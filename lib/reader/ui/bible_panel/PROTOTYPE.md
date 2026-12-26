# Window-of-chapters Bible loader prototype

## What was built

Both reader panels now share one chapter-window system:

- `lib/reader/chapter_window_view_model.dart` (`ChapterWindowViewModel<C>`)
  owns the generic window state for a content type `C`:
  - a `ChapterWindowScrollState` (chapter/verse `Reference` plus fractional
    offset) updated by the panel as it scrolls and by `ReaderViewModel` as
    navigation or cross-panel sync moves the reader;
  - a configurable window of chapters (`windowRadius`, default 2 around the
    scroll chapter, crossing book boundaries through `BibleNavigation`);
  - `ChapterWindowEntry<C>` entries keyed by
    `(sourceId, bookId, chapter)` carrying content, loading, and error state;
  - prefetch of every chapter entering the window at the leading edge and
    eviction of chapters that leave it;
  - serialized loads through `SerialQueue` with a window-generation guard so
    results from an abandoned window are dropped. Chapters retained by a window
    slide keep their loaded state; any retained entry still loading is
    rescheduled under the new window generation;
  - an optional source-id listenable: when it changes (for example the current
    Bible), the window is re-derived for the new source with fresh loads and old
    entries evicted. Acquisition failures become per-entry error state instead
    of throwing.
- `lib/reader/bible_window_view_model.dart` specializes the generic loader for
  `BibleService` USFM content:
  `ChapterWindowViewModel<BibleChapterContent>`, with `sourceId` being the
  current `bibleId`.
- `lib/reader/hebrew_greek_window_view_model.dart` specializes the same loader
  for `HebrewGreekDatabase` words:
  `ChapterWindowViewModel<List<HebrewGreekWord>>`, with a fixed source id.
- `ReaderViewModel` lazily constructs `bibleWindow` and `hebrewGreekWindow`,
  forwards every reader position change into both, and disposes both. Laziness
  means the parallel Bible window does not load while its panel is hidden.
- `lib/reader/ui/scroll/chapter_window_scroll_view.dart`
  (`ChapterWindowScrollView<C>`) is the shared scroll view for both panels. It
  renders the contiguous loaded chapters plus loading/error slivers at the
  leading and trailing ends, collapsing an empty window to one loading or error
  UI. Scrolling stops at the loaded edge and cannot pass it. The view reports
  user scrolling back to the window view model and `ReaderViewModel`, follows
  external `ReaderViewModel.position` changes, and re-anchors on window slides
  using `SyncLayout` / chapter geometry.
- `lib/reader/ui/bible_panel/bible_window_panel.dart` and
  `lib/reader/ui/hebrew_greek_panel/panel.dart` both render from the shared
  windowed scroll view. `BibleWindowChapter` and the window-entry path of
  `HebrewGreekChapter` are passive chapter renderers that publish
  `ChapterGeometryChangedNotification` for sync.
- `ReaderBody` keeps both panels mounted across navigation so they follow the
  shared reader position instead of rebuilding from a chapter key.
- Unit tests cover window sliding, eviction, prefetching, Bible switching,
  stale-load guarding, and acquisition error state for both content loaders.
  Widget tests cover both panels rendering their chapter windows and sliding
  together on navigation.

## What was simplified

- The scroll view keeps a stable `center` sliver key inside the window and
  changes centers only when that chapter leaves the window. Window slides
  capture the viewport-top `SyncPosition` before rebuilding and resolve it in
  the new `SyncLayout` to re-anchor, but the correction is applied in a
  post-frame jump rather than pre-paint layout correction.
- In-flight chapter loader calls are not cancellable; an abandoned call still
  occupies the serial queue until it finishes, though its result is discarded.
- `HebrewGreekChapter` retains its old `ReaderChapterViewModel` path because
  word-study tests still embed it standalone; the reader panel uses the new
  window-entry path. Likewise legacy `BiblePanel`, `BibleChapter`, and
  `InfiniteScrollView` files remain for their existing tests but are no longer
  used by the reader screen.
- Geometry measurement exists in both chapter renderers rather than being
  extracted into a shared helper, to avoid rewriting legacy chapter code.
- Error state is read-only (no retry tap); evicting and re-entering a chapter
  reloads it. Resource-update reloads reuse `reload()` from
  `ReaderViewModel.reloadChaptersForBible` for the Bible window.
- Loading and error edge placeholders use a fixed 200px height so scroll
  extents stay measurable, and an empty window shows a single centered loading
  or error state.
- The prefetch scope is exactly the `+/-K` window (loads start at the center
  and continue toward the leading side); there is no separate lookahead beyond
  the window.

## Open questions

- Should the generic scroll view expose a controller/API object (`captureAnchor`,
  `alignTo`, `currentViewportPosition`) instead of the current panel wiring?
- Should `Anchor`/`SyncPosition` move out of `reader_view_model.dart` into the
  shared scroll-sync model so the scroll view does not depend on the reader view
  model?
- Should the legacy `InfiniteScrollView`, `BiblePanel`, `BibleChapter`, and
  `ReaderChapterViewModel` be deleted once word-study's standalone chapter usage
  is migrated?
- How should error entries be retried or surfaced (inline retry, re-acquisition
  prompt, or fall back to hiding the parallel panel as the old panel did)?
- Should chapter geometry measurement be extracted so both chapter renderers
  share one implementation?
- Can re-anchoring be made pre-paint (or content offsets estimated) to avoid
  even the theoretical one-frame shift when changing center slivers or when a
  leading chapter finishes loading and changes height?
- Should window radius derive from viewport height / chapter density instead of
  a fixed `K`?
