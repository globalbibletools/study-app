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
its presence and `localUpdatedAt` revision, dropping unchanged states, and
using `rxdart` `switchMap` for latest-wins chapter loads. The stream emits
`AudioChapter?`: `null` means the requested chapter is missing (no resource,
missing local file/timings, or a remote 404/missing timings), including a later
resource change that removes it. Other load failures remain stream errors.
Late subscribers receive the current value, `null` can later become a chapter
again, and stream errors do not cancel the watch.

**Speakers stay pull-only.** `AudioQueryService.getSpeakers()` returns the
speaker groups for each testament and the player loads them once up front. No
speaker watch or book-list API is added.

**Reload only requests a chapter.** `AudioPlayerViewModel` serializes all
commands and player-callback mutations through `SerializedCommandsMixin`.
`_reload` runs inside the command queue, updates the desired source/reference,
enters the loading state, pushes a `_ChapterRequest`, stops the current audio,
and returns without touching the network. Same-chapter navigation only seeks
within the loaded timing data and does not emit a chapter request. A new
request cancels the previous request token so stale work and stale completions
are superseded.

**The request stream drives chapter loading and applying.**
`_chapterRequests` is `switchMap`ped into `watchChapter`, with each event
tagged by its request. `watchChapter` does all local/remote file work outside
the command queue; each event is applied back inside the command queue so the
view model has a single writer. The apply is the only place the loading state
leaves: it ignores stale requests, reads `player.playing` at apply time,
replaces timings/audio, seeks to the requested reference for a new chapter or
preserves the current reference when the same chapter's resource changes, and
resumes if the player was playing. Play and pause are ignored while loading
because there is no audio to control. `null` maps to
`AudioFileMissingError`, actual errors map to `AudioUnknownError`, and the
watch remains open so a later resource change recovers. `openAt` and the other
navigation commands complete when the request's first result is applied, or
throw `CancelledError` when superseded (`openAt`; fire-and-forget navigation
swallows cancellation).

# Implementation Notes

- `lib/domains/resources/resource_query_service.dart` provides
  `watchResource` using Drift's single-row watch and row equality dedupe.
- `lib/domains/bible_core/audio_query_service.dart` exposes `watchChapter` and
  `getChapter` returning nullable chapter data; `getSpeakers` remains
  non-observable.
- `AudioPlayerViewModel` owns a broadcast request controller for chapter
  requests, tags `switchMap` events with their request, and applies them as
  queued tasks.
- Timing caches remain keyed by `localUpdatedAt`, so reloads read fresh timings
  after a download, delete, or replacement.

# Alternatives

- **Watch speakers too.** Adds query and stream management for data that
  changes rarely and is only read when switching books.
- **Throw for missing chapters.** `AudioMissingException` would use the stream
  error channel for a normal state that changes over time; `null` keeps expected
  unavailability in the data path while real failures stay errors.
- **Keep a separate `getChapter` call and chapter watch.** Fetches twice and
  requires ignoring the first watch event; letting the request stream drive the
  watch with queued applies keeps one load path.
- **Use `ResourceService` change callbacks.** Callbacks fire after mutations,
  miss the current state for late subscribers, and couple audio to service
  notification timing instead of resource row state.

# References

- [Audio Query Service](2026-12-29-audio-query-service.md)
- [rxDart Stream Composition](2026-12-29-rxdart-stream-composition.md)
- `lib/domains/bible_core/audio_query_service.dart`
- `lib/domains/resources/resource_query_service.dart`
- `lib/features/audio_player/audio_player_view_model.dart`
