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

**The database's `unitOfWork` method is the canonical entry point.** It
delegates to `ReadingPlanUnitOfWork.run`, which ensures the database is open,
runs the callback in one transaction, hands it a unit of work exposing the
five transaction-bound repositories, and closes repository access when the
callback returns. Units of work never nest. This matches
2026-11-25-unit-of-work.md; resources' static `run` front is expected to
migrate to the same shape.

**Repositories keep writes and service-support reads only.** View-facing
reads (plan summaries, day activity, verse read states, month progress)
live in `ReadingPlanQueryService`, which reads the shared database directly
and never touches the repositories or the domain services. Repositories
stay reachable only through the unit of work, so nothing outside a
transaction can write.

**Prefer Drift's typed query builders over raw SQL.** Typed selects, updates,
batches, and `selectOnly` aggregations give compile-time guarantees on
columns. Raw SQL survives only where SQLite needs expressions Drift cannot
express — the `date(rs_date)` day filter and the window-function resume CTE —
and those live as helpers on the database file so every repository and the
query service shares one copy. Every `customSelect`/`customUpdate` declares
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

- Keep the static `ResourceUnitOfWork.run` shape for symmetry with
  resources: rejected, because the unit-of-work decision already crowned
  `database.unitOfWork`, and the database method needs no locator and is
  easier to test.
- Keep broad read methods (`list`, `listForDate`, `getBookStats`) on the
  repositories for tests: rejected, because every live caller reads through
  the query service; dead read surfaces drift from the read models.

# References

- 2026-11-25-unit-of-work.md
- 2026-12-31-query-services.md
- 2026-12-30-resource-query-service.md
