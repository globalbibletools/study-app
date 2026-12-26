# Per-Field Reactive Settings Repository

- Date: 2026-12-26
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

User settings lived in one `UserSettings` service that read and wrote
`SharedPreferences` fields directly and announced changes through a single
broadcast stream of key/value events. Consumers either rebuilt from the whole
stream or polled getters, and each write persisted before notifying, so fast
interactions waited on disk and duplicate notifications depended on comparing
stored values after the write completed.

Settings also mixed raw stored representations into the application:
`themeMode` was a nullable string mapping to `ThemeMode`, `locale` returned
`Locale('en')` when unset and needed a separate `hasSetLocale` flag, and
`VerseLayout` lived beside the settings service.

# Decisions

**One repository owns every setting in `lib/data/`.** `SettingsRepository`
loads `SharedPreferences`, runs migrations, and mounts each setting as a
public `Setting<T>` property. There is no grouping yet; per-field granularity
makes future grouping an ownership choice rather than a notification change.

**Each setting is a `Setting<T>` mounted directly on the repository.** A
`Setting<T>` is a `ValueListenable<T>` with a synchronous optimistic value and
`set()`/`clear()` methods. Consumers read `.value`, write `.set(value)`, clear
`.clear()`, and subscribe to the `Setting` itself; there are no wrapper
getters, setters, or listenable aliases. The setting owns its current value,
last persisted value, normalization, equality, optional default, and pending
persistence operation. Notifications fire only when the normalized value
actually changes.

**Persistence is optimistic and coalesced through one shared `SerialQueue`.**
`set()` and `clear()` update the value before persistence begins and inline
their queued persistence closure. A queued operation checks the latest pending
state when it runs, so rapid sets collapse into one write, rapid clears remove
once, and mixed set/clear sequences settle on the latest operation. Multi-key
writes stay ordered. The repository is a never-disposed process singleton, so
its queue is never closed.

**Defaults make clear reset the value while removing storage.** A setting with
a default is non-nullable and `clear()` resets it to that default; a nullable
setting without a default clears to `null`. `clear()` persists removal by
passing `null` to the setting's persist callback, so `Setting` has no separate
remove option and each persistence callback removes its key or keys when given
`null`. Setting the same value still skips persistence when it matches the
last persisted value.

**Narrow types at the repository boundary.** `themeMode` is a `ThemeMode`
(stored as `'light'`/`'dark'`, absent meaning system, and setting system
removes the key). `locale` is a nullable `Locale` (null means unset and
replaces `hasSetLocale`). `VerseLayout` moves into the repository file.
`currentReference` is one `Reference` setting over the existing book, chapter,
and verse keys and normalizes away `endVerse` on write.
`occurrenceParallelBibles` compares with `listEquals` and stores an
unmodifiable value. Font-scale constants and `normalizeFontScale` remain the
single normalization source as statics on the repository, with an identity
normalizer when none is supplied. Stored keys, defaults, and shapes stay
identical to the old `UserSettings`.

**Only the existing change consumers become reactive.** `ReaderViewModel`
subscribes to `currentBible`, including the ephemeral fallback to the global
repository. `ReaderSettingsViewModel` forwards the repository's per-field
`Setting` listenables instead of snapshotting values or listening for changes.
Widgets that only render a setting read the repository directly; the view
model keeps the supporting resource lists, zoom routing, parallel-Bible
toggle, and acquisition commands. Other consumers keep their getter/setter
calls through `.value` and `.set()`. `AppState` keeps its shape but uses the
narrowed theme mode directly, and the `Locale('en')` fallback moves to its
consumers.

# Implementation Notes

- `lib/data/setting.dart` defines the reusable per-field notifier with
  optional default, normalization, and custom equality.
- `lib/data/settings_repository.dart` owns all fields, the shared queue, and
  the migrated `settings_migrations.dart`.
- `lib/services/settings/` and its tests are removed.
- `FakeUserSettings` in tests subclasses `SettingsRepository` and overrides
  the `currentReference` and `currentBible` getters with test `Setting`s.
- `ARCHITECTURE.md` is intentionally left alone; the data-oriented rewrite is
  owned by T64.

# Alternatives

- **Scoped snapshot stream.** A prototype in the reactive-settings worktree
  exposed immutable settings snapshots and scoped streams. It is superseded by
  per-field `ValueNotifier`s because snapshots still couple unrelated fields
  into one notification and rebuild audience, and every consumer must diff
  snapshots to find which field changed.
- **Keep the key/value changes stream.** Consumers would still filter by
  string key, lose the current value on late subscription, and cannot narrow
  rebuilds to a specific field without the same per-field listenables.
- **Private settings with repository getter/setter wrappers.** The first
  version exposed each field as a private `Setting` plus a value getter,
  listenable getter, and setter. Mounting the `Setting` directly carries the
  same read-only notification behavior with one property per setting and
  without repeating four members for every field.
- **Write-then-notify persistence.** Awaiting disk before exposing a new value
  makes gestures and toggles lag behind input and forces callers to refresh
  after writes; optimistic updates keep readers synchronous while the shared
  queue serializes disk work.
- **Group settings into sections now.** Premature grouping would decide which
  fields belong together before consumers need section-level notifications;
  per-field listenables can later back grouped listenables without changing
  storage or consumer APIs.

# References

- [Reactivity Patterns](2026-11-18-reactivity-patterns.md)
- [Serialized View Model Commands](2026-11-25-serialized-view-model-commands.md)
- [Four-Layer Architecture](2026-11-18-four-layer-architecture.md)
- `lib/data/setting.dart`
- `lib/data/settings_repository.dart`
