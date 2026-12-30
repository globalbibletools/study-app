# Observable Audio Chapters

- Date: 2026-12-29
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

The audio query service initially exposes only non-observable queries. When an
audio resource is downloaded, replaced, or removed while a chapter is loaded,
the player does not notice until the user navigates again. Making every audio
query observable would also add churn for speaker lists, which rarely change
and do not need live updates.

# Decisions

**Only chapter data is observable.** `AudioQueryService` uses
`ResourceQueryService.watchResource(type, id)` to expose
`watchChapter(source, bookId, chapter)`, mapping the watched resource row to
its `localUpdatedAt` revision, dropping unchanged revisions, and using
`rxdart` `switchMap` for latest-wins chapter loads. The stream emits
`AudioChapter` values and emits `AudioMissingException` when the chapter is
unavailable; a late subscriber receives the current chapter or error, and a
later resource change can recover back to an available chapter.

**Speakers stay pull-only.** `AudioQueryService.getSpeakers()` returns the
speaker groups for each testament and the player loads them once up front. No
speaker watch or book-list API is added.

**The player treats chapter changes as a reload.** `AudioPlayerViewModel`
keeps one `SubscriptionMixin`-tracked subscription to an `rxdart` `switchMap`
over its current chapter key. The first watch event or error for a key is
ignored because the reload path already loaded that chapter. Later events or
errors call the existing `_reload(..., force: true)` path as if loading a new
chapter, so resource updates reuse the normal local-fallback and
timing-cache-revision logic without a separate apply path. Changing chapter,
source, or book switches the watch stream; closing clears the watch.

# Implementation Notes

- `lib/domains/resources/resource_query_service.dart` provides
  `watchResource` using Drift's single-row watch and row equality dedupe.
- `lib/domains/bible_core/audio_query_service.dart` exposes `watchChapter`;
  `getSpeakers` and `getChapter` remain available as non-observable queries.
- `AudioPlayerViewModel` owns a broadcast request controller for the current
  chapter key, switches the active chapter watch with `switchMap`, and reloads
  through `_reload(force: true)` when the watch emits a change.
- Timing caches remain keyed by `localUpdatedAt`, so the forced reload reads
  fresh timings after a download, delete, or replacement.

# Alternatives

- **Watch speakers too.** Adds query and stream management for data that
  changes rarely and is only read when switching books.
- **Apply watched chapter state directly in the player.** Duplicates the
  existing reload path and risks diverging error/fallback handling; forcing the
  normal reload keeps one code path.
- **Use `ResourceService` change callbacks.** Callbacks fire after mutations,
  miss the current state for late subscribers, and couple audio to service
  notification timing instead of resource row state.

# References

- [Audio Query Service](2026-12-29-audio-query-service.md)
- [rxDart Stream Composition](2026-12-29-rxdart-stream-composition.md)
- `lib/domains/bible_core/audio_query_service.dart`
- `lib/domains/resources/resource_query_service.dart`
