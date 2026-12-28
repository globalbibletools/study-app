# Recreated Window View Models

- Date: 2026-12-28
- Status: In Review
- Supersedes: None
- Superseded By: None
- Related: [Edge-Triggered Chapter Window](2026-12-29-edge-triggered-chapter-window.md)

# Context

`ChapterWindowViewModel` previously accepted a `sourceIdListenable` and
mutated in place when the source changed: it swapped `_sourceId`, re-derived
the desired window, and — because every `ChapterWindowKey` embeds the source
id — dropped all loaded chapters and re-seeded. An in-place `reload()` did the
equivalent work for resource content changes. The mutation machinery
(listener lifecycle, mutable `_sourceId`, `_scheduleLoadedRefresh`) existed
solely to support these paths, yet neither path preserved anything the reader
view model did not already own: the reader tracks the authoritative position
(`_position` / `_displayReference` / `anchor`) and pushes it into the window
via `updateScrollState`, so the window's scroll state is a downstream mirror.

# Decisions

**A window view model is bound to one source for its lifetime.** The source id
is construct-time state (`required this.sourceId`), not a mutable field. When
the current bible changes — or the bible resource changes on disk — the
`ReaderViewModel` disposes the old `BibleWindowViewModel` and recreates it
lazily from the current reader position. There is no `reload()` on the window;
reloading *is* recreating.

**The scroll view already tolerates window swaps.**
`ChapterWindowScrollView.didUpdateWidget` re-subscribes when
`widget.window` changes, and chapter widgets key on source id, so a source
change rebuilds them either way.

# Implementation Notes

- Nobody may cache `reader.bibleWindow` across builds; the getter may hand
  out a fresh instance after any reader notification. Always re-read it in
  `build`.
- Position preservation across a swap is implicit: the recreated window seeds
  from `_windowInitialReference()` (`_chapterOf(_position) ??
  _displayReference ?? anchor.value`), which is exactly what the in-place
  path preserved.
- `reloadChaptersForBible` still ignores events for bibles other than the
  current one; it just disposes and notifies instead of calling into the
  window.
- The cost is a seed spinner where in-place reload kept stale content
  visible; in the reload scenario (resource re-acquired or replaced) the
  stale content is wrong anyway.

# Alternatives

**Keep in-place source switching.** Rejected: the mutation path preserved
almost nothing (center chapter and scroll reference only), both of which the
reader already tracks, while requiring listener lifecycle management and a
mutable source field on every window view model.

# References

- [Reactivity Patterns](2026-11-18-reactivity-patterns.md)
- [Resource Handles and File-change Callbacks](2026-12-27-resource-file-holder-callbacks.md)
