# Prototype: signals-based audio player view model

Comparison prototype, not a production decision. The repository remains
stream-based; this explores replacing the view model's hand-rolled stream
plumbing with the `signals` package.

## Dependency check

Added with `flutter pub add signals_core signals_flutter` against the
worktree-local `.pub-cache` (network was available):

- `signals_core` 7.0.0 (published 2026-05-26)
- `signals_flutter` 7.1.0 (published 2026-05-29)
- `preact_signals` 7.0.0 transitive (published 2026-05-26)

All three are current, active releases from the `rodydavis/signals.dart`
project (`dartsignals.dev`), with Dart SDK `^3.5.0` / Flutter `>=1.17.0`.
They resolved cleanly and analyze/test green, so no clone was hand-rolled.
The ecosystem is small and adds one transitive package, `preact_signals`.

## Size

Formatted line counts (`dart format`):

| File | Before | After |
| --- | ---: | ---: |
| `lib/features/audio_player/audio_player_view_model.dart` | 977 | 598 |
| `lib/domains/audio/audio_repository.dart` | 464 | 486 |
| `lib/rxutils/async_map_latest.dart` | 65 | 61 |

The view model is down ~39%. The repository grew slightly because value
equality (`AudioTiming`, `AudioChapterState`, `AudioSpeakersState`) and the
`_resourceRevision` comparison helper moved into models, even though the
second drift query, `_isAudioAvailable`, and `_loadChapter`'s throw/catch
fallback paths are gone.

## What signals absorbed

Read top-to-bottom in the constructor, the reactive graph is:

1. `reference`, `audioSource`, `isVisible`, `repeatMode` — public
   `FlutterSignal`s (the `signals_flutter` factory returns a signal that also
   implements Flutter's `ValueNotifier`).
2. `_bookId` — computed from visibility + reference.
3. `_speakersAsync` — `streamSignal` over `AudioRepository.watchSpeakers`.
   The callback reads `_bookId`, so the stream is cancelled and recreated
   automatically when the book changes.
4. `effectiveSource` — computed over `audioSource` + speakers + reference,
   including the fallback to the first available speaker. It is a pure
   derived value; the fallback is no longer written back into `audioSource`.
5. `_chapterKey` — computed source/book/chapter key.
6. `_chapterAsync` — `streamSignal` over
   `AudioRepository.watchChapter(...)`, recreated when `_chapterKey` changes.
7. One `effect` (`_onAudioGraphChanged`) maps speakers/chapter
   `AsyncState` transitions to the player: it applies chapter state, maps
   stream errors to unavailable/missing, and calls the existing imperative
   apply path.

This removed `_ensureSpeakersWatch`/`_cancelSpeakersWatch`,
`_ensureChapterWatch`/`_cancelChapterWatch` and their `Completer` initial-value
machinery, the `needsReload` calculation in `_reload`, and the three
near-identical cancellation wrappers (`_runReactiveReset`,
`_reloadIgnoringCancellation`, `_onChapterWatchState`). Watch cancellation on
close now falls out of `isVisible`/`reference` driving the stream keys.

## What stayed imperative

- `CancellationScope` latest-wins sequencing around player operations
  (`stop` -> `setAudioSource` -> `seek` -> resume), including
  `PlayerInterruptedException` handling.
- Repeat-mode position tracking, verse-repeat seek-back, and player
  state/error stream handlers.
- Next/previous verse navigation via `BibleNavigation` and
  position -> reference mapping.
- Player event subscriptions via `SubscriptionMixin` (signals do not manage
  the `just_audio` event streams).
- Command completion: `openAt`/`jumpTo`/`changeSource` still need to await a
  chapter application. An `_AppliedSignature` record plus a `Completer` and
  apply/command generations bridge from the async effect back to callers; a
  same-chapter jump still takes the imperative seek shortcut.

## Repository cleanup and deviations

- **`AudioSpeakersState.available` dropped.** This deviates from the in-review
  ADR (`2026-12-29-reactive-audio-repository.md`), which says speakers report
  book-level availability. Nothing in production reads it; removing it deletes
  the second drift query in `watchSpeakers` and `_isAudioAvailable`, halves
  the streams combined for speakers, and updates repository tests. The now
  unused `combineStreams2` helper and its tests were removed from `rxutils`.
- **Value equality.** `AudioTiming`, `AudioChapterState` subclasses, and
  `AudioSpeakersState` now implement value equality; speaker equality uses the
  existing `_resourceRevision` record (records compare structurally), replacing
  `_speakersStatesEqual` / `_audioResourcesEqual`. `List.unmodifiable` is kept
  only in `watchSpeakers`; the view model no longer re-wraps the list.
- **Flattened `_loadChapter`.** Missing local directory/audio/timings/chapter
  now return `null` and fall through to streaming instead of throwing
  `FileSystemException`/`StateError` into a catch-with-debug-log. One behavioral
  difference: an unexpected local I/O error (e.g. unreadable file) now reaches
  `getChapter`'s outer catch and returns unavailable rather than silently
  falling back to streaming; the remote path still catches and logs debug
  failures while returning `null`.
- **Drift-like watch behavior.** `watchSpeakers` and `watchChapter` return
  streams that can be re-subscribed after cancel and re-emit current state.
  `asyncMapLatest` was switched from a single-subscription `StreamController`
  to `Stream.multi(..., isBroadcast: true)` with per-listener latest-wins
  state, so re-listening to the same `watchChapter` stream works like a drift
  `.watch()`. Tests pin subscribe/cancel/subscribe-current for both watches.
- **`effectiveSource` is derived, not written back.** Previously an unavailable
  selection caused the view model to overwrite `audioSource` with the fallback
  speaker. Now `audioSource` keeps the user's selection and `effectiveSource`
  chooses the playable fallback; the widget checks the active menu item against
  `effectiveSource`. If the original source becomes available again it is
  selected again instead of being silently forgotten.
- **Position mapping guard.** Because `reference` now drives the watch key,
  `_positionStreamHandler` ignores stale positions from a previously loaded
  chapter and does not clear `reference` to null when position is null/unmapped
  during loading. Otherwise old player positions could flip the graph key back
  while a new chapter loads.

## Widget/view-model surface changes

The view model no longer extends `ChangeNotifier`. `isVisible`, `repeatMode`,
`audioSource`, and `reference` are public signals; `reference` is a
`FlutterSignal` and still implements `ValueNotifier`, so existing
`reference.addListener`/`ValueListenable` consumers (reader highlight and
persistence) work unchanged. `BottomAudioPlayer` switched from
`ListenableBuilder` to `SignalWidget` and reads signals in `build`. Two reader
call sites now check `isVisible.value`; everything else in the widget layer is
unchanged.

## Candid assessment

**Ergonomics / readability.** The reactive graph is genuinely clearer: the
dependency from visibility/reference -> speakers -> effective source ->
chapter is expressed once and declaratively, and watch replacement/cancellation
no longer needs completers or manual bookkeeping. Value equality is load-bearing
though: signals dedupe on `==`, so without model equality (and records for
keys/signatures) duplicate stream events would re-trigger effects. The
`StreamSignal` wrapper also adds `AsyncState` ceremony: every consumer must
handle loading/data/error, and stale-data ordering during key changes still
needed key-tagged records (`_keyed`) because the chapter stream can briefly hold
the previous value while the key computed has already changed. Stream errors
are mapped by the single effect (speakers/chapter `AsyncError` -> missing /
unavailable); the `_StreamFailure` wrapper was dropped in the trimmed version,
so errors are not keyed and a stale error racing a key change would be treated
as current — acceptable for this prototype, not polished.

**Async effects are not a substitute for sequencing.** `effect` callbacks are
synchronous (they flush at the end of the signal write/batch), which makes
watch setup/cancel deterministic in tests. But applying chapter state is async
(player stop/set/seek/resume). Signals did not absorb that; the prototype still
needs an `_AppliedSignature`, a waiter `Completer`, and apply/command
generations to let `openAt`/`jumpTo` await effects and preserve same-chapter
seek behavior. That plumbing is about the same size as the old `needsReload`
logic, just localized in one place rather than spread across cancellation
wrappers. The `CancellationScope` player core remained easiest to keep
imperative.

**Testing semantics.** Effects/computeds are synchronous and require no
scheduler/ticker, but repository streams are still asynchronous, so tests still
`pumpEventQueue()`/await stream events. `StreamSignal.value` lazily subscribes
on first read even outside an effect, which is convenient for widgets but
surprising if you expect reads to be pure; the view model's effect is created
in the constructor and starts watches only once visibility/reference produce a
key. Disposing `StreamSignal`s and the effect cancels watch subscriptions;
plain/computed signals rely on VM teardown for their internal references.

**Flutter integration.** `FlutterSignal` as `ValueNotifier` made the
`reference` migration nearly free, and `SignalWidget`'s implicit tracking
removed the `ListenableBuilder` wrapper with a small diff. Caveat:
`SignalWidget` tracks every signal read during `build` through a global
`onSignalRead` hook, including signals read inside computed getters, so the
widget can rebuild on intermediate `AsyncState` transitions (e.g. speakers
loading) rather than only on final values. `SignalsMixin`/`Watch` in v7 are
deprecated in favor of `SignalWidget`/`SignalBuilder`, so the integration API
is still moving. Overall: signals are a good fit for the repository watch
state graph, and less of a fit for the async player command/application
sequencing.

## Verification

Ran after the changes (per `docs/DEVELOPMENT.md`):

```
flutter analyze
dart format --output=none --set-exit-if-changed .
flutter test
```

All passed. Repository tests include the new re-subscribe current-state tests;
existing view-model tests pass with only the removed `available` field from
`AudioSpeakersState` and the drift-like stream handling change in
`asyncMapLatest`.
