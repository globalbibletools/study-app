# Audio Query Service

- Date: 2026-12-29
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

The audio domain was a mutable `AudioService` backed by an in-memory
`AudioTimingDatabase` cache keyed by book and a custom `ResourceService`
change callback registry. Availability, local-versus-streaming selection, and
timing cache invalidation all lived in the service, and cached timings could
outlive a download, delete, or replacement. The player mixed local and
streaming data through exception paths and owned its own callback
bookkeeping.

# Decisions

**One `AudioQueryService`, no audio service.** `AudioQueryService` lives in the
`bible_core` domain and is a process singleton in the service locator. It owns
audio models, the resource id mapping, timing parsing, timing caching, and
local/streaming fallback. It performs no mutations and never acquires or
prompts. `AudioService`, `AudioTimingDatabase`, and the audio resource-change
callback registry are removed.

**Speakers are pulled once per testament.** `getSpeakers()` returns the speaker
groups for each testament. `AudioPlayerViewModel` loads them once up front and
reuses them when switching books. Chapter availability is handled by the
chapter request rather than a separate speaker availability flag.
`getChapter(source, bookId, chapter)` returns `AudioChapter?` with the audio URL
and parsed timings together; `null` means no playable chapter is available
while other failures remain errors. The player only consumes the URL and
timings and never knows whether they came from local files or streaming.
Observable chapter updates are described in [Observable Audio
Chapters](2026-12-29-observable-audio-chapters.md).

**Local playback falls back to streaming as a package.** When the resource is
installed the service tries local audio and local timings. If either cannot be
played, it falls back to streaming for both audio URL and timings. If neither
works, `getChapter` returns `null`. Removed-but-installed resources stay
playable.

**Timing caches follow the resource row revision.** Parsed timings are cached
per resource id and `localUpdatedAt` revision separated by local and streaming
origin, and pruned when the revision changes. `getChapter` reads the current
row and revision so download, delete, or replacement never returns stale
cached timings.

**The player drives chapter watches from queued requests.**
`AudioPlayerViewModel` loads speakers once. A queued reload only updates the
desired state, enters loading, and pushes a chapter request; the request stream
`switchMap`s to `watchChapter` and applies results back through the command
queue. `null` becomes `AudioFileMissingError` and other failures become
`AudioUnknownError`. Resource changes reach the player through the row watch
rather than service callbacks.

# Implementation Notes

- `lib/domains/bible_core/audio_query_service.dart` contains the query service,
  the `Testament` and `AudioChapter` models, the book-key list, and the timing
  cache.
- `lib/domains/bible_core/audio_timing.dart` owns the `AudioTiming` model, and
  `audio_timing_database.dart` owns binary timing parsing and per-chapter data.
- `ResourceQueryService` supplies the resource row and speaker queries.
- `AudioPlayerViewModel` uses `SerializedCommandsMixin` for serialized
  commands and queued chapter applies, `SubscriptionMixin` for its
  subscriptions, and `rxdart` to combine playback streams and switch chapter
  watches.
- `AudioService` and `FakeAudioService` are removed.

# Alternatives

- **Keep a service above a timing database.** Splits availability and cache
  invalidation from resource rows and keeps a second observation mechanism
  next to the resource database.
- **Mixed local/streaming sources.** Combining a local audio file with remote
  timings (or the reverse) risks mismatched timing data; fallback switches both
  together.
- **Cache timings by book or source.** Survives delete/replacement and returns
  stale data; keying by resource row revision ties cache lifetime to the row
  that represents the installed file.
- **Emit chapter events from `ResourceService` listeners.** Callbacks fire
  after mutations and couple audio to service notification timing instead of
  resource row state.
- **Throw a missing-chapter exception from the watch.** Uses the error channel
  for an expected state that can recover later; `null` keeps missing chapter
  data in the value stream.

# References

- [Data Repositories](2026-12-25-data-repositories.md)
- [Domains and Features](2026-12-26-domains-and-features.md)
- [Resource Handles and File-change Callbacks](2026-12-27-resource-file-holder-callbacks.md)
- [rxDart Stream Composition](2026-12-29-rxdart-stream-composition.md)
- `lib/domains/bible_core/audio_query_service.dart`
- `lib/domains/bible_core/audio_timing.dart`
- `lib/domains/bible_core/audio_timing_database.dart`
