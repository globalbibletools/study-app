# Instantiable Reader

- Date: 2026-12-04
- Status: Draft — design settled, not yet a decision record
- Related: [Four-Layer Architecture](../decisions/2026-11-18-four-layer-architecture.md),
  [Reactivity Patterns](../decisions/2026-11-18-reactivity-patterns.md),
  [Vertical Slices](../decisions/2026-11-19-vertical-slices.md),
  [Serialized View Model Commands](../decisions/2026-11-25-serialized-view-model-commands.md)

# Context

The reading view — Hebrew/Greek panel, parallel Bible panel, app bar, and
audio player — exists once, wired to global state. `NavigationViewModel` is a
`getIt` singleton holding the current reference, sync position, and
persistence; `HomeManager` is a singleton owning the audio view model, keypad,
word-study session, and search context; `ReadingSessionViewModel` is a
singleton fetched directly by panel managers. Showing a verse from the
similar-verses list therefore requires hijacking the one global reader
through "hard navigation" side effects and a floating return pill.

We want a reader that can be instantiated multiple times with independent
state: once for the root reading view, and once per route that wants to show
a verse (today: tapping an occurrence in the similar-verses list) without
disturbing the reader the user came from.

# Requirements

1. The Hebrew/Greek panel and parallel Bible panel are attached to a view
   model that can be created multiple times, holding the current reference
   and the loaded chapters in the current window.
2. Reading-session features are disableable, so the reading-session view
   model is simply not attached when disabled.
3. The app bar is customizable: the settings menu and the reading-plan button
   can be removed.
4. The audio player and its view model are isolated per reader instance.
5. Audio pauses when its reader stops being the current view.

# Current state

- `NavigationViewModel` (`getIt` singleton, `ui/home/common/`) — anchor
  reference, sync position, active source, flashed verse, persistence to
  `UserSettings`, and `bindAudioReference()`, which makes the nav VM follow
  the audio player's position. Only valid with exactly one audio instance.
- `HomeManager` (`getIt` lazy singleton, `ui/home/`) — constructs
  `AudioPlayerViewModel`, owns keypad/chooser state, word-study session,
  search context, panel toggle; subscribes to `hardNavigation` to pause and
  rejump audio, dismiss word study, and clear search context. Its `dispose()`
  disposes the global `ReadingSessionViewModel` — a latent lifetime bug.
- Panels — chapters are windowed widgets keyed by
  `hg-<bookId>-<chapter>`/`bi-<bookId>-<chapter>` with per-chapter local
  managers; `infinite_scroll_view.dart` couples to the global nav VM for
  sync; `HebrewGreekPanelManager` still fetches
  `getIt<ReadingSessionViewModel>()` directly, while chapter verse read
  states live on session-owned `ReadingSessionChapterViewModel`s.
- `HomeAppBar` — hardcodes drawer button, reading-plan toggle, audio, panel
  toggle.
- Word study — an `Offstage`/`TickerMode` overlay layer above the home
  scaffold with its own nested `Navigator`; similar-verses tap calls
  `jumpToContextReference` (temporary preview, `persist: false`, manual
  scroll-offset bookkeeping) and mounts a floating return pill.

# Target design

## ReaderViewModel

A page-scope view model, constructed and disposed by its view:

```
ReaderViewModel
├── persistenceEnabled: bool        root: true (restores + persists); secondary: false
├── initialReference: Reference?   secondary: the verse to show; root: from settings
├── anchor / sync position / active source   (moved out of NavigationViewModel)
├── panel state (single vs parallel)
├── audioPlayerViewModel           owned; constructed with the reader; disposed with it
├── readingSessionViewModel?       injected; root: global instance; secondary: null
├── appBarConfig                   feature flags + optional chooser/keypad slot
├── isActive signal                driven by route observers; audio pauses on false
└── onNavigate callback            home manager may register side effects
```

Loaded chapters stay as keyed widgets rebuilt against the reader's anchor and
sync position; the "window" is the anchor plus sync state on the view model,
not a list of chapter objects.

The global `NavigationViewModel` disappears. The persisted last-read
reference remains app state, written only by the root reader (restoration at
startup; the secondary reader never reads or writes it).

## Reading session

`ReadingSessionViewModel` stays globally registered — its timer is app-global
by design — but it is injected into the reader as a nullable dependency.
Every direct `getIt<ReadingSessionViewModel>()` in the panel managers and
panel area becomes constructor injection through the reader view model, and
all checkbox/HUD/overlay/guide touchpoints handle null. The
`HomeManager`-disposes-a-singleton bug is fixed as part of this.
`startSession`'s navigate-to-resume-target applies to the reader the session
is attached to (the root reader).

Per-chapter verse read state is owned by the session, not the home slice.
`ReadingSessionViewModel` creates a `ReadingSessionChapterViewModel` on demand
per `(bookId, chapter)`:

- Lookup is `session.chapterViewModel(bookId, chapter)`. It returns null when
there is no active session or the book is outside the plan; a non-null result
is the chapter's `readingModeEnabled`, so panels no longer combine
`hasActiveSession` with plan book membership themselves.
- The chapter view model's public contract is `states`
(`Map<int, VerseReadState>`), `revision`, and `toggleVerseRead(verse)`.
Widgets get the read side only.
- `toggleVerseRead` computes the next read value from the current state and
fire-and-forgets the session's existing `setVerseRead` command, which keeps
rollover, time accrual, goal checks, and book-completed events. There are no
optimistic updates; state lands after the command round-trip when the session
applies fresh states to the chapter view model. The session is the sole writer
(`applyStates` stays session-private), and command failures are logged in the
session path rather than in widgets.
- Chapter view models own their state lifecycle: fetching states from the
queries, applying them, and guarding against stale async results with a
last-write-wins token. The session coordinates when they refresh: on creation,
after a command round-trip, and when a session starts. Starting a session
clears and refills existing entries, ending a session clears them all, and day
rollover does not clear them because verse read states are cumulative per
plan, not per day.
- The renderer treats read states as paint-only: checkbox geometry derives
from a reference glyph, not the read state, so a state flip ends in
`markNeedsPaint`. `RenderHebrewGreekText.updateCheckedVerses` diffs old and new
state maps per verse itself; `revision` remains only a spurious-rebuild
guard. `readingModeEnabled` stays a separate input because checkbox presence
changes layout and keeps its full-update and relayout path.
- `HebrewGreekChapterManager` no longer owns verse read state; it keeps text
loading, glosses, and RTL. The chapter widget subscribes to its injected
nullable chapter view model and forwards checkbox taps to `toggleVerseRead`.

Rejected alternative: a single stream of verse events on the session, with
each chapter fetching and merging its own snapshot. That was rejected because
every chapter would re-implement snapshot/delta merging and load guarding, and
verse read state ownership would stay in the home slice instead of the
reading-plan slice.

The secondary reader does not engage with reading-session state at all.

## App bar

`HomeAppBar` is configured through the reader view model:

- root: drawer/settings button, reading-plan button, audio, panel toggle,
  reference chooser + keypad;
- secondary: no settings menu, no reading-plan button, no guide bubbles; a
  back button in the leading slot pops to the similar-verses list;
- whether the secondary reader gets the reference chooser/keypad is
  undecided; it is designed as an optional slot so it can be added later
  without rework.

## Audio

Each reader owns its `AudioPlayerViewModel` (already instance-shaped today).
The audio-reference binding moves from the global nav VM to the owning
reader: audio position seeks the reader; a seek within the reader pauses and
rejumps its audio (today's `hardNavigation` audio semantics, now internal to
the reader). The `hardNavigation` stream itself is deleted — the remaining
side effects it carried either evaporate with routes (word study, search
context) or become per-reader behavior.

Pausing is route-based: a `RouteObserver` marks the reader inactive on
`didPushNext` and active on `didPopNext`; the reader pauses its audio when it
becomes inactive. There is no auto-resume. All pushed routes pause the
reader's audio — with one exception: the parallel-translations sheet does
not pause, because the Hebrew text remains on screen.

Background playback on app-background is unaffected: route observers do not
fire, so `JustAudioBackground` behavior is unchanged.

## Word study as routes

The word-study overlay layer is deleted. Word study becomes routes on the
app navigator:

- long-press a word → word-details **bottom panel** route;
- from it → similar-verses route;
- tapping an occurrence in the list → **pushes a secondary reader route**
  configured with that verse, persistence off, no session, stripped app bar.

The overlay layer, its `PopScope` interception, `WordStudySession`,
`OccurrenceSearchContext`, the floating return pill, and the manual
scroll-offset bookkeeping are all deleted; the similar-verses route beneath
the reader preserves list state and scroll position naturally. Returning
from word study to the root reader keeps the flash-the-word effect: the
long-pressed word flashes when the word-details route pops and the reader is
revealed.

Because the bottom panel is a real route, pushing it triggers the root
reader's route observer and pauses its audio — the pause-on-covered rule
applies uniformly.

# Settled behaviors

From design review, all confirmed:

- Pause applies to the root reader under *any* pushed route (settings,
  reading sheet, dialogs) — a deliberate change from today, where audio keeps
  playing under covers.
- No auto-resume when the covering route pops; the user taps play.
- Word study from a secondary reader is allowed; reader stacks can nest
  recursively (`reader → panel → list → reader → …`). Recursion capping is
  consciously deferred.
- Flash-on-pop is kept (see above).
- The reading-session timer keeps accruing while the user is in a secondary
  reader, and session overlays (goal reached, book completed) surface only
  when the user returns to the root reader. Accepted as out of scope.
- Wakelock is unaffected: home remains the root route, never disposed while
  covered, so enable-at-start/disable-at-dispose stays correct.
- Multiple `just_audio` players coexist safely in principle because covered
  readers are paused (at most one plays at a time), but the
  `just_audio_background` notification behavior with multiple instances needs
  manual verification on Android and iOS during implementation.

# Task sequence

Ordered; 1–3 are the heavy, risky work and land first.

1. **Reader view model extraction** — move anchor/sync/active-source/flash
   out of `NavigationViewModel` into `ReaderViewModel` with the persistence
   flag; rewire `infinite_scroll_view.dart` and `panel_area.dart`; keep the
   root reading view behaviorally identical.
2. **Reading session injection** — nullable session through chapter/panel
   managers, panel area, app bar, HUD/overlays, guides; fix the singleton
   disposal bug; session navigates its attached reader.
3. **Audio isolation + route-aware pausing** — per-reader audio, rebind the
   audio-reference binding to the reader, route-observer activation, no
   auto-resume, parallel-translations exception.
4. **Configurable app bar** — feature flags plus optional chooser/keypad
   slot; back button for the secondary reader.
5. **Word study to routes** — bottom panel route, similar-verses route,
   secondary reader route pushed from the list; delete overlay layer,
   `PopScope` interception, session/search-context state, and the return
   pill; preserve flash-on-pop.
6. **Cleanup** — dissolve `HomeManager` into root reader plus chrome
   (drawer, onboarding, changelog, guides); remove `getIt.isRegistered`
   conditionals; inject dependencies into `HebrewGreekChapter` and the panel
   managers explicitly.

Each step is verified with `flutter analyze && dart format --output=none
--set-exit-if-changed . && flutter test` per `DEVELOPMENT.md`. When the
design is implemented (or immediately before the first PR, per `AGENTS.md`),
this plan is promoted to a decision record in `docs/decisions/`.

# Deferred

- Capping recursive reader nesting.
- Reading-session timer/overlay behavior while the user reads elsewhere.
- Reference chooser/keypad in the secondary reader (slot designed, adoption
  undecided).
