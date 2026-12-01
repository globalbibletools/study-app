# Bundled SQLite

- Date: 2026-11-30
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

`sqflite` uses the SQLite library supplied by each platform. Device and OS
versions therefore determine the engine, its compile-time features, and its
bug fixes. Host tests run on `sqflite_common_ffi` with a bundled `sqlite3`
build, so tests and production do not exercise the same SQLite. See
[Bundled SQLite plan](../plans/bundled-sqlite.md) for the investigation.

# Decisions

- The app ships one pinned SQLite build on every supported platform, using
  `package:sqlite3` 3.x's build-hook-provided prebuilt library through
  `sqflite_common_ffi`.
- The app keeps the `sqflite` API and its current database code. The global
  sqflite factory is replaced once at startup, before any database opens.
- The `sqflite` plugin remains temporarily to resolve the legacy database
  directory on Android, iOS, and macOS, preserving existing database paths.
- The app does not use `source: system`; the version is pinned by the
  `sqlite3` package version in `pubspec.lock`.
- A vendored SQLite amalgamation is a fallback only if custom build flags or a
  fully offline build becomes necessary.

# Implementation Notes

`configureDatabaseFactory()` in `lib/services/database/database_factory.dart`
runs from `main()` before the service locator initializes databases. It sets
the FFI factory and its databases path. New platforms use an app-private
support directory; mobile and macOS use the existing sqflite path.

The bundled build currently reports SQLite 3.53.2 and includes FTS5, JSON,
RTREE, math functions, and foreign keys. Future raw SQL must account for
`SQLITE_DQS=0` (no double-quoted string literals).

Removing the `sqflite` plugin later requires an explicit path or migration
because it currently provides the legacy path. Database code should be left
untouched during the engine switch so migration behavior stays identical.

# Alternatives

- Keep the platform SQLite: rejected because it preserves engine drift.
- `sqlite3_flutter_libs` with `sqlite3` 2.x: rejected because that integration
  is obsolete and tied to older native build scripts.
- Drift: rejected because it uses the same SQLite engine but would require
  rewriting the data layer and adopting code generation.
- Direct `sqlite3` without sqflite: rejected because it replaces the existing
  query API without improving pinning.
- Vendored amalgamation: deferred; useful only for custom compile options or
  offline reproducibility.

# References

- [Bundled SQLite plan](../plans/bundled-sqlite.md)
- [SQLite package build hooks](https://pub.dev/packages/sqlite3)
- [sqflite_common_ffi](https://pub.dev/packages/sqflite_common_ffi)
