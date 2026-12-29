# Reactive Audio Repository

- Date: 2026-12-29
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

The audio domain was a mutable `AudioService` backed by `ResourceService`
change callbacks and an in-memory `AudioTimingDatabase` cache keyed by book.
Availability, local-versus-streaming selection, timing cache invalidation, and
reactivity all lived in the service, and the player subscribed to a custom
callback registry that only fired after resource mutations. Late subscribers
could miss the current state, an unavailable chapter did not recover as a value
transition, and cached timings could outlive a download, delete, or
replacement.

# Decisions

**One `AudioRepository`, no audio service.** `AudioRepository` is a process
singleton in the service locator. It owns audio models, the resource id
mapping, timing parsing, timing caching, local/streaming fallback, and
reactive chapter/speaker state. It performs no mutations and never acquires or
prompts.

**Reactivity comes from `ResourceRepository`.** Narrow reactive queries
(`watchResource`, `watchResourcesByPath`) watch the resource database directly
and dedupe unchanged results. Audio state does not use `ResourceService`
change listeners.

**Speakers are watched for a book's testament with book-level availability.**
`watchSpeakers(bookId)` combines the testament's speaker groups with the
book's audio resource rows and reports a `AudioSpeakersState` carrying the
speakers and whether any resource for that book is playable. Audio resources
are stored per book, so availability is book-level; no books API is exposed
until a consumer needs one. Installed resources remain playable even when
their server state is removed.

**Chapter data has explicit available/unavailable states.**
`getChapter` returns an `AudioChapterState` and `watchChapter` returns a
stream of it. `AudioChapterAvailable` carries the audio URL and parsed
timings together; `AudioChapterUnavailable` is a value, not an error or a
closed stream. The player only consumes the URL and timings and never knows
whether they came from local files or streaming.

**The watcher behaves like a Drift watch.** It emits the current state to a
late subscriber, reloads on relevant resource row changes with latest-wins
async loads, ignores unrelated row invalidations, stays open and recovers when
a resource becomes available again, and cancels/ignores stale work on
unsubscribe.

**Local playback falls back to streaming as a package.** When the resource is
installed the repository tries local audio and local timings. If either cannot
be played, it falls back to streaming for both audio URL and timings. If
neither works, it emits unavailable. Removed-but-installed resources stay
playable.

**Timing caches follow the resource row revision.** Parsed timings are cached
per resource id and revision derived from the watched resource row, separated
by local and streaming origin, and pruned when the revision changes. Direct
`getChapter` reads the current row and revision so download, delete, or
replacement never returns stale cached timings.

**The player subscribes to the watches.** `AudioPlayerViewModel` subscribes to
the speaker and chapter watches, reacts to their value transitions, and
unsubscribes on close or dispose. There is no audio changes stream.

# Implementation Notes

- `lib/domains/audio/audio_repository.dart` contains the repository, audio
  models (`AudioTiming`, `AudioSpeakersState`, and the `AudioChapterState`
  hierarchy), and private binary timing parsing.
- `AudioService`, `AudioTimingDatabase`, the custom resource-change callback
  registry, and `FakeAudioService` are removed.
- `ResourceRepository` gains `watchResource` and `watchResourcesByPath`.
- Shared stream helpers live under `lib/rxutils/`: `combineStreams2` (with
  `combineStreams3`) composes latest-value streams and `asyncMapLatest` runs
  latest-wins async transforms without hand-managed subscription state. The
  audio watches use both.
- `AudioPlayerViewModel` uses `SubscriptionMixin` for its stream
  subscriptions; `subscribeStream` returns the tracked subscription handle so
  dynamically replaced watches can be cancelled individually.

# Alternatives

- **Keep a service above a timing database.** Splits availability and cache
  invalidation from resource row changes and keeps a second observation
  mechanism next to the resource database.
- **Emit chapter events from `ResourceService` listeners.** Callbacks fire
  after mutations, cannot give late subscribers the current state, and couple
  audio to service notification timing instead of resource row state.
- **Mixed local/streaming sources.** Combining a local audio file with remote
  timings (or the reverse) risks mismatched timing data; fallback switches both
  together.
- **Cache timings by book or source.** Survives delete/replacement and returns
  stale data; keying by resource row revision ties cache lifetime to the row
  that represents the installed file.
- **Expose a books API now.** No consumer needs the full book list; a
  book-level availability flag covers the current player and keeps the surface
  narrow.

# References

- [Data Repositories](2026-12-25-data-repositories.md)
- [Domains and Features](2026-12-26-domains-and-features.md)
- [Resource Handles and File-change Callbacks](2026-12-27-resource-file-holder-callbacks.md)
- `lib/domains/audio/audio_repository.dart`
- `lib/domains/resources/resource_repository.dart`
