# Window-of-chapters Bible loader prototype

## What was built

Both reader panels share one chapter-window system:

- `lib/reader/chapter_window_view_model.dart` (`ChapterWindowViewModel<C>`)
  owns the generic window state for a content type `C`:
  - a scroll `Reference` updated by the panel as it
    scrolls and by `ReaderViewModel` as navigation or cross-panel sync moves
    the reader; out-of-range references are ignored;
  - a configurable window of chapters (`windowRadius`, default 2 around the
    scroll chapter, crossing book boundaries through `BibleNavigation`);
  - `LoadedChapter<C>` entries keyed by `(sourceId, bookId, chapter)`;
  - prefetch of every chapter entering the window at the leading edge and
    eviction of chapters that leave it;
  - serialized loads through `SerialQueue` with a window-generation guard so
    results from an abandoned window are dropped. Chapters retained by a window
    slide keep their loaded state; any retained entry still loading is
    rescheduled under the new window generation;
  - separate seed state (`seedState`) for the initial empty window, plus
    `leadingState`/`trailingState` for edge prefetch, so loading and error
    placeholders only render where they belong;
  - acquisition failures are stored per chapter. A failed edge stays failed
    across window slides instead of retrying on every chapter change, and an
    explicit `retry()` (wired to the error UI) clears failures and reschedules.
  Window view models are bound to one source for their lifetime and resolve
  their shared references (`BibleRepository`, `ResourceService`,
  `HebrewGreekDatabase`) from the service locator at construction; subclasses
  implement `loadChapter`, and constructors carry instance data only (the
  bible id, the initial reference, the acquisition callback).
- `lib/reader/bible_window_view_model.dart` specializes the generic loader for
  `BibleRepository` USFM content (acquiring missing bibles through
  `ResourceService`):
  `ChapterWindowViewModel<BibleChapterContent>`, with `sourceId` being the
  current `bibleId`. A declined Bible acquisition disables the parallel panel
  through `onAcquisitionUnavailable`.
- `lib/reader/hebrew_greek_window_view_model.dart` specializes the same loader
  for `HebrewGreekDatabase` words:
  `ChapterWindowViewModel<List<HebrewGreekWord>>`, with a fixed source id.
- `ReaderViewModel` owns the current Bible's language: `bibleTextDirection` is
  fetched once per Bible at construction and on every Bible change, with
  superseded fetches discarded. Chapter content carries no direction — the
  panel passes the reader-level direction into the chapter widgets.
  `ReaderViewModel` also lazily constructs `bibleWindow` and
  `hebrewGreekWindow`, forwards every reader position change into both, and
  disposes both. Laziness means the parallel Bible window does not load while
  its panel is hidden.
- `lib/reader/scroll_sync_model.dart` owns `Anchor`, `SyncPosition`, and the
  `ReaderScrollSync` interface used by the scroll view, so the shared scroll
  view does not depend on `ReaderViewModel`.
- `lib/reader/ui/scroll/chapter_window_scroll_view.dart`
  (`ChapterWindowScrollView<C>`) is the shared scroll view for both panels. It
  renders the contiguous loaded chapters plus loading/error slivers at the
  leading and trailing ends, collapsing an empty window to one loading or error
  UI. Scrolling stops at the loaded edge and cannot pass it. The view reports
  user scrolling back to the window view model and `ReaderScrollSync`, follows
  external position changes, and re-anchors on window slides using
  `SyncLayout` / chapter geometry. `ChapterWindowScrollController` exposes the
  viewport book lookup needed by the zoom UI. The sync layout is cached per
  frame and invalidated on scroll, window, geometry, and size changes.
- `lib/reader/ui/bible_panel/bible_window_panel.dart` and
  `lib/reader/ui/hebrew_greek_panel/panel.dart` both render from the shared
  windowed scroll view. `BibleWindowChapter` and `HebrewGreekChapter` are
  passive chapter renderers that publish `ChapterGeometryChangedNotification`
  for sync. Geometry measurement is shared via
  `chapter_geometry_measure.dart` and `bible_geometry.dart`.
- `ReaderBody` keeps both panels mounted across navigation so they follow the
  shared reader position instead of rebuilding from a chapter key.
- Unit tests cover window sliding, eviction, prefetching, Bible switching,
  stale-load guarding, acquisition error state and retry, in-place reload, and
  out-of-range references for both content loaders. Widget tests cover both
  panels rendering their chapter windows and sliding together on navigation.

## What was removed or simplified

- Legacy `BiblePanel`, `BibleChapter`, `InfiniteScrollView`, and
  `ReaderChapterViewModel` were deleted after migrating word-study's standalone
  chapter test to the window entry path.
- Redundant per-edge load tokens were removed; the window-generation and
  disposed guards already drop stale results.
- The `ChapterWindowScrollState` wrapper and its `fraction` field were removed;
  the view model stores the scroll `Reference` directly, and the scroll view
  re-anchors from `SyncPosition`/`SyncLayout`.
- Each chapter renderer owns one `SizeChangedLayoutNotifier`; the scroll view no
  longer wraps chapters in a second notifier.
- Error state is retryable from the scroll view; retrying reschedules failed
  loads without clearing already loaded chapters.

## Open questions

- Can re-anchoring be made pre-paint (or content offsets estimated) to avoid
  even the theoretical one-frame shift when changing center slivers or when a
  leading chapter finishes loading and changes height?
- Should window radius derive from viewport height / chapter density instead of
  a fixed `K`?
- Should failed in-place refreshes during `reload()` surface a retryable error
  rather than preserving the previous chapter content?
