# Reading Plans on a Shared Drift Database

- Date: 2027-01-01
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

Reading plans ran on a private sqflite `ReadingSessionDatabase` that exposed
raw repositories and a `ReadingPlanQueries` getter, while the rest of the app
had moved to Drift databases owning their schema (resources, corpus). The
domain needed the same shape: one database owning schema and migrations, a
transaction-bound unit of work for writes, and a query service for view reads
— with the six v9 tables, the on-disk `reading_session.db` path, and
v1–v9 upgrade behavior unchanged.

The resources split (#299) established that shape but fronted the unit of
work with a static `ResourceUnitOfWork.run` that resolves the registered
database. The unit-of-work decision
(2026-11-25-unit-of-work.md) instead describes the entry point hanging off
the database. The two domains disagreed on which side owns it.

# Decisions

**`ReadingPlanDatabase` owns the schema, migrations, and the unit of work.**
It declares the six v9 tables with their legacy SQL names, keeps
`schemaVersion => 9` and the `assets/schemas/reading_session*.sql` create and
upgrade steps (including the v3 legacy-goal and v4 materialization hooks), and
exposes no repository accessors. `VerseInventoryProvider` and the legacy
daily-goal provider are injected so the locator can wait for migration before
clearing the legacy setting.

**The unit of work's static `run` is the canonical entry point.**
`ReadingPlanUnitOfWork.run(database, action)` ensures the database is open,
runs the callback in one transaction, hands it a unit of work exposing the
five transaction-bound repositories, and closes repository access when the
callback returns. Units of work never nest. This matches the resources
shape (`ResourceUnitOfWork.run`); the database itself exposes no unit-of-work
method, so the database file imports nothing from the unit of work and the
dependency runs one way: unit of work and repositories import the database.
Reading plans passes the database explicitly where resources resolves the
registered one, keeping the unit of work free of locator lookups.

This revises the entry point sketched in 2026-11-25-unit-of-work.md, which
put `unitOfWork` on the database: putting it there makes the database file
import the unit-of-work file while the unit of work imports the database,
a circular dependency the static entry point avoids.

**Repositories keep writes and service-support reads only.** View-facing
reads (plan summaries, day activity, verse read states, month progress)
live in `ReadingPlanQueryService`, which reads the shared database directly
and never touches the repositories or the domain services. Repositories
stay reachable only through the unit of work, so nothing outside a
transaction can write.

**Prefer Drift's typed query builders over raw SQL.** Typed selects, updates,
batches, and `selectOnly` aggregations give compile-time guarantees on
columns. Raw SQL survives only where SQLite needs expressions Drift cannot
express: the `date(rs_date)` day filter (legacy rows may carry time-of-day
components) and the window-function resume CTE. Each call site carries its
own query tailored to what it needs — the session count, the day's
`read_seconds`/`verses` totals, the day's session rows — rather than sharing
a helper through the database, keeping the database pure schema and
migration infrastructure. Every `customSelect`/`customUpdate` declares
`readsFrom`/`updates` so Drift query invalidation stays correct.

**Backup row mapping is shared.** The `Value<int>`/`Value<String>` helpers
that translate backup row maps into table companions live in
`backup_rows.dart` next to `parseBackupRows` and `pickBackupColumns`, with
tolerant int parsing so old JSON exports that stored numbers as strings keep
importing.

# Implementation Notes

- The unit of work closes by throwing from its repository getters, matching
  the resources pattern; repositories themselves are plain and permanently
  valid.
- Tests assert read models through `ReadingPlanQueryService` and exact rows
  through the repositories' `exportAll` backup reads, not through repository
  read methods that duplicate the query service.
- `SessionActivity` exposes the session `endTime` so day-activity assertions
  do not need repository access.

# Alternatives

- Put the entry point on the database (`database.unitOfWork`), as
  2026-11-25-unit-of-work.md originally sketched: rejected after review —
  the delegation makes the database and unit-of-work files import each
  other, and the static `run` matches what resources already does.
- Keep broad read methods (`list`, `listForDate`, `getBookStats`) on the
  repositories for tests: rejected, because every live caller reads through
  the query service; dead read surfaces drift from the read models.

# References

- 2026-11-25-unit-of-work.md
- 2026-12-31-query-services.md
- 2026-12-30-resource-query-service.md
