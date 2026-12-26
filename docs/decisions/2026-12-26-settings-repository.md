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
loads `SharedPreferences`, runs migrations, and exposes each setting as a
typed value, a setter, and a read-only listenable. There is no grouping yet;
per-field granularity makes future grouping an ownership choice rather than a
notification change.

**Each field is a private `Setting<T>`.** A `Setting<T>` is a
`ValueListenable<T>` with a synchronous optimistic `set()`. The value and its
listeners update before persistence begins. Persistence runs through one
shared `SerialQueue` with latest-wins semantics: a queued write persists the
value that is current when the task runs and skips when it already matches the
last persisted value. Rapid sets collapse into one write and multi-key writes
stay ordered. Notifications fire only when the normalized value actually
changes. The repository is a never-disposed process singleton, so its queue is
never closed.

**Public API is getter/setter plus `ValueListenable`.** Setting instances stay
private; consumers receive only the read side. This keeps consumers on their
existing getter and setter names while preventing writes outside the
repository. Test doubles can subclass the repository because the public
surface is getters and methods.

**Narrow types at the repository boundary.** `themeMode` is a `ThemeMode`
(stored as `'light'`/`'dark'`, absent meaning system, and setting system
removes the key). `locale` is a nullable `Locale` (null means unset and
replaces `hasSetLocale`). `VerseLayout` moves into the repository file.
`currentReference` is one `Reference` setting over the existing book, chapter,
and verse keys and normalizes away `endVerse` on write.
`occurrenceParallelBibles` compares with `listEquals` and stores an
unmodifiable value. Font-scale constants and `normalizeFontScale` remain the
single normalization source as statics on the repository. Stored keys,
defaults, and shapes stay identical to the old `UserSettings`.

**Only the existing change consumers become reactive.** `ReaderViewModel`
subscribes to `currentBibleListenable`, including the ephemeral fallback to
the global repository. `ReaderSettingsViewModel` listens to the per-field
listeners of the settings it exposes instead of the old changes stream.
Other consumers keep their getter/setter calls. `AppState` keeps its shape but
uses the narrowed theme mode directly, and the `Locale('en')` fallback moves to
its consumers.

# Implementation Notes

- `lib/data/setting.dart` defines the reusable per-field notifier with
  optional normalization and custom equality.
- `lib/data/settings_repository.dart` owns all fields, the shared queue, and
  the migrated `settings_migrations.dart`.
- `lib/services/settings/` and its tests are removed.
- `FakeUserSettings` in tests subclasses `SettingsRepository` and overrides the
  reading-position and current-Bible surface.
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
