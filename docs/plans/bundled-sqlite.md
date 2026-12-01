# Bundled SQLite

- Date: 2026-11-30
- Status: Implemented (Android verified; iOS build pending)
- Related: [Bundled SQLite decision](../decisions/2026-11-30-bundled-sqlite.md),
  [Four-Layer Architecture](../decisions/2026-11-18-four-layer-architecture.md),
  [Development](../DEVELOPMENT.md)

# Context

Production databases are reached through `sqflite`, which delegates to the
SQLite library shipped by the platform: Android's framework SQLite,
iOS/macOS's system `libsqlite3`, and so on. The engine therefore varies with
the OS version and device. The Android 16 emulator, for example, reports
SQLite 3.50.6; older supported devices are older still. Host tests already run
against a bundled engine (`sqlite3` through `sqflite_common_ffi`), so tests and
production exercise different SQLite implementations.

The app has these requirements:

- Open existing database files and run the reading-plan migrations
  (`assets/schemas/reading_session_1..9.sql`), preserving `user_version`.
  `reading_session_9.sql` already avoids `ALTER TABLE ... DROP COLUMN` because
  older Android SQLite versions lack it.
- Support foreign keys, `PRAGMA foreign_keys`, `PRAGMA user_version`,
  `ON CONFLICT`, `date()`/`strftime()`, `GLOB`, and `LIKE`.
- Keep host tests on FFI and keep the existing database API and initialization
  layer intact.

The app does not currently use FTS5, JSON1, custom SQL functions, or custom
collations. FTS5 and JSON1 should still be available for future search work.

# Options

| Option | Assessment |
|---|---|
| Keep `sqflite` with the system SQLite | Rejected. It preserves the current engine drift and the production/test mismatch, and keeps old-device SQL limitations. |
| `sqlite3_flutter_libs` + `sqlite3` 2.x + `sqflite_common_ffi` | Rejected. `sqlite3_flutter_libs` is end-of-life at 0.6.0; the old line required per-platform Flutter build scripts. It would pin an older engine than the current `sqlite3` package. |
| `sqlite3` 3.x build hooks + `sqflite_common_ffi` | Recommended. `sqlite3` bundles prebuilt SQLite for Android, iOS, macOS, Linux, and Windows and loads it through Dart build hooks/code assets. `sqflite_common_ffi` exposes that engine through the existing sqflite API. This is the same stack the tests already use. |
| Drift / `drift_flutter` | Rejected for now. Drift is also built on `sqlite3` and would deliver the same pinned engine, but it requires rewriting the repositories and database API to drift's query model and code generation for no engine benefit. |
| Vendor the SQLite amalgamation | Not needed. It is available through `sqlite3`'s `source: source` hook option and is worth considering only if we need custom compile flags or an offline, in-repo source of truth. It adds source maintenance and build time for no current requirement. |
| Bypass sqflite and use `sqlite3` directly | Rejected. It would require replacing the repository/query API without improving engine pinning. |

# Recommendation

Use `package:sqlite3` 3.x's default bundled SQLite through
`sqflite_common_ffi` on every platform. Keep the existing `sqflite` API and
imports. Keep the `sqflite` plugin temporarily for one job only: resolving the
legacy database directory so existing databases open in place.

Pinning is by the `sqlite3` package version in `pubspec.lock`. The resolved
`sqlite3` 3.3.4 currently bundles SQLite 3.53.2. Its default build includes
FTS5, JSON functions, RTREE, math functions, foreign keys, and session
support. It also compiles with `SQLITE_DQS=0`, so double-quoted *string
literals* are disabled; the app currently has no such SQL and should keep
using parameters or single-quoted literals.

For future offline/reproducible builds, the same engine can be compiled from a
vendored `sqlite3.c` with the `sqlite3` hook's `source: source` option. Do not
use `source: system`, which would reintroduce the platform-library drift.

# Implementation

1. Promote `sqlite3` and `sqflite_common_ffi` from dev dependencies to direct
   dependencies. Keep `sqflite` for its API and legacy path lookup.
2. Add `lib/services/database/database_factory.dart`. It resolves the old
   sqflite database directory on Android, iOS, and macOS, uses the app support
   directory elsewhere, then installs `databaseFactoryFfi` and sets the
   resolved path. Existing files therefore stay at their current paths.
3. Call it from `main()` after `WidgetsFlutterBinding.ensureInitialized()` and
   before `setupServiceLocator()` / `getIt.allReady()`, so no database is
   opened through the platform plugin.
4. Keep all database code and test setup unchanged; tests continue to select
   `databaseFactoryFfi` themselves.

# Compatibility

- SQLite file format is stable across these versions. Existing system-created
  databases, including the downloaded bibles/glosses built by
  `database_builder`, open with the bundled engine.
- `user_version` handling is unchanged; sqflite still owns version checks and
  `onCreate`/`onUpgrade`.
- Reading-plan migrations v1-v9 already run in tests under this same bundled
  engine. The v9 rebuild remains in place because old app versions still run on
  system SQLite.
- No schema uses FTS5, JSON1, `RETURNING`, `UPSERT`, strict tables, generated
  columns, or custom collations/functions. The bundled build covers everything
  used today and includes FTS5/JSON for future work.
- Database paths are unchanged: Android
  `/data/user/0/<package>/databases`, iOS/macOS Documents. Linux/Windows now
  use an app-private support directory because sqflite never supported those
  platforms.
- macOS is covered. Linux and Windows become functional rather than gaining a
  release channel. Web is not covered by `sqflite_common_ffi` (an experimental
  wasm package would be needed) and is not a target.

# Verification

- `flutter analyze` and `dart format --output=none --set-exit-if-changed .`
  pass.
- The full host test suite passes with `flutter test`.
- Android debug APKs for `android-arm64` and `android-x64`, and a release x64
  APK, build and contain `libsqlite3.so`. The release APK also launches over
  the existing install; release data cannot be inspected with `run-as`.
- On an Android 16 x86_64 emulator, installing the debug build over an existing
  app preserved the reading-plan database (`user_version` 9, plan count
  unchanged) and the hebrew/greek, lexicon, and resource databases. A temporary
  debug probe reported SQLite 3.53.2 from the bundled library versus 3.50.6
  from the emulator's system SQLite; the probe was removed.
- iOS/macOS release builds and App Store upload were not run in this Linux
  worktree and remain release checks.

# Risks and follow-ups

- Run `flutter build ipa` (and a macOS build if supported) before release.
  Flutter 3.50 is past the Flutter 3.41 fixes for `sqlite3` 3.x code-asset
  builds. An App Store upload may warn that the prebuilt `sqlite3` binary has
  no debug symbols; upstream treats this as non-blocking.
- The `sqlite3` build hook downloads prebuilt binaries from GitHub releases and
  verifies their SHA-256. CI and release builds need network access or a warm
  hook cache. A vendored amalgamation removes that dependency.
- Binary size grows by about 1.7-1.8 MB per ABI uncompressed for SQLite.
  Android split APKs and the app bundle absorb this per-ABI; expect a similar
  addition on Apple platforms.
- `sqflite` remains because it supplies the legacy database path and the
  familiar API. Removing it later means switching imports to `sqflite_common`,
  replacing `Sqflite.firstIntValue`, and providing an explicit path or one-time
  migration on Android. Do this as its own change, not as part of the engine
  switch.
- Replacing sqflite's default factory logs a benign startup warning ("You are
  changing sqflite default factory"). It can be silenced by not using the
  sqflite plugin, which is the same future cleanup.
- Future raw SQL must respect the bundled compile options, notably
  `SQLITE_DQS=0`: use bound parameters or single-quoted string literals.
- Bump `sqlite3` deliberately and rerun the migration/host tests when adopting
  a new SQLite version; the lock file is the pin that keeps all devices on the
  same engine.
- `database_builder` is a separate host package with its own `sqlite3`
  constraint. Keep its generated schema within the app engine's feature set,
  and align the two versions when changing the app pin.
