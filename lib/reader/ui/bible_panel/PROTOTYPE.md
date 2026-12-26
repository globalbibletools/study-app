# Window-of-chapters Bible loader prototype

## What was built

- `lib/reader/bible_window_view_model.dart` (`BibleWindowViewModel`) owns the
  parallel Bible panel's state:
  - a `BibleScrollState` (chapter/verse `Reference` plus fractional offset)
    updated by the panel as it scrolls and by `ReaderViewModel` as navigation
    or cross-panel sync moves the reader;
  - a configurable window of chapters (`windowRadius`, default 2 around the
    scroll chapter, crossing book boundaries through `BibleNavigation`);
  - `BibleChapterState` entries keyed by `(bibleId, bookId, chapter)` carrying
    lines, loading, error, and text direction;
  - prefetch of every chapter entering the window at the leading edge and
    eviction of chapters that leave it;
  - serialized loads through `SerialQueue` with a window-generation guard so
    results from an abandoned window are dropped. Chapters retained by a window
    slide keep their loaded state; any retained entry still loading is
    rescheduled under the new window generation.
  - a subscription to the current Bible listenable: changing Bibles re-derives
    the window for the new `bibleId` with fresh loads and evicts old entries.
    Acquisition failures become per-entry error state instead of throwing.
- `ReaderViewModel` lazily constructs `bibleWindow`, forwards position changes
  into it, and disposes it. Laziness means the window does not load while the
  parallel panel is hidden.
- `lib/reader/ui/bible_panel/windowed_scroll_view.dart` renders only the
  chapters currently in `BibleWindowViewModel.windowChapters`. User scrolling
  updates the view model scroll state and reports `SyncPosition` when this
  panel is the active source; external `ReaderViewModel.position` changes
  reposition the panel. The active/follower contract matches
  `InfiniteScrollView`.
- `lib/reader/ui/bible_panel/bible_window_chapter.dart` is a passive chapter
  renderer for `BibleChapterState`: it renders USFM lines, a spinner while
  loading, or an error message, and publishes `ChapterGeometryChangedNotification`
  for `SyncLayout`.
- `lib/reader/ui/bible_panel/bible_window_panel.dart` wires the windowed scroll
  view into `ReaderBody` in place of the old `BiblePanel`. The old
  `BiblePanel`/`BibleChapter`/`InfiniteScrollView` remain for the Hebrew/Greek
  panel.
- Unit tests in `test/reader/bible_window_view_model_test.dart` cover window
  sliding, eviction, prefetch in the scroll direction, Bible switching, stale
  load guarding, and acquisition error state.

## What was simplified

- The scroll view keeps a stable `center` sliver key inside the window and
  changes centers only when that chapter leaves the window. Window slides
  capture the viewport-top `SyncPosition` before rebuilding and resolve it in
  the new `SyncLayout` to re-anchor, but the correction is applied in a
  post-frame jump rather than pre-paint layout correction.
- In-flight `BibleService.getChapter` calls are not cancellable; an abandoned
  call still occupies the serial queue until it finishes, though its result is
  discarded.
- Geometry measurement was duplicated from `BibleChapter` rather than
  extracted into a shared helper, to avoid touching legacy code.
- Error state is read-only (no retry tap); evicting and re-entering a chapter
  reloads it. Resource-update reloads reuse `reload()` from
  `ReaderViewModel.reloadChaptersForBible`.
- Loading and error placeholders use a fixed 200px height so window geometry
  remains measurable.
- The prefetch scope is exactly the `+/-K` window (loads start at the center
  and continue toward the leading side); there is no separate lookahead beyond
  the window.

## Open questions

- Should the window key be just `(bookId, chapter)` with `bibleId` held at the
  window level, or is always including `bibleId` worth the extra map churn?
- How should error entries be retried or surfaced (inline retry, re-acquisition
  prompt, or fall back to hiding the parallel panel as the old panel did)?
- Should chapter geometry measurement be extracted so old and new chapter
  widgets share one implementation?
- Can re-anchoring be made pre-paint (or content offsets estimated) to avoid
  even the theoretical one-frame shift when changing center slivers or when a
  leading chapter finishes loading and changes height?
- Should window radius derive from viewport height / chapter density instead of
  a fixed `K`?
