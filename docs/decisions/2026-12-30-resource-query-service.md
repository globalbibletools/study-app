# Resource Query Service and Write Repositories

- Date: 2026-12-30
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

The resources domain read and wrote through one Drift-backed
`ResourceRepository`. View models, widgets, and `ResourceService` all held
that repository directly, so its public surface mixed reactive view reads and
watches with manifest writes and install-state mutations. The reading-plan
domain already separates mutations behind a unit of work; resources needed the
same boundary while keeping Drift's schema ownership and zone-bound
transactions.

# Decisions

**Keep `ResourceDatabase` as the shared Drift database.** It owns the schema,
migrations, and `SchemaVersion` 2 `resources.db` path, is registered as a
singleton in the service locator, and exposes no repository accessors. It
provides `ResourceDatabase.unitOfWork`, which opens one Drift transaction and
passes a `ResourceUnitOfWork` to the callback.

**`ResourceUnitOfWork` owns the write repositories.** It exposes `resources`
(`ResourceRepository`) and `languages` (`ResourceLanguageRepository`). The
repositories take the database and an open check in their constructors, reject
calls after the callback returns, and never open transactions themselves.
Units of work reject nesting. Repositories cannot be obtained outside a unit
of work.

**`ResourceRepository` is the resource write model.** It keeps manifest
replacement, install-state updates, and the service-support reads
`isInstalled`, `getResource`, and `getResourceVersion`.
`ResourceLanguageRepository` owns language manifest replacement.

**`ResourceQueryService` is the view-facing read surface.** It reads the shared
`ResourceDatabase` directly, never depends on repositories or
`ResourceService`, and is registered as a singleton. It owns all resource and
language gets and watches, keeping get and watch methods over the same mapping
queries.

**Services keep external I/O outside the unit of work.** `ResourceService`
uses `ResourceDatabase.unitOfWork` only for repository operations. Manifest
fetches, downloads, file operations, handle callbacks, and change
notifications run outside the transaction. `ResourceService.resourceExists`
stays on the service because it checks local file and handle availability.
`ResourceService.getTextDirection` is removed; callers resolve directions
through `ResourceQueryService.getLanguageForResource` and keep the existing
left-to-right fallback.

# Implementation Notes

- `lib/domains/resources/resource_database.dart` holds schema, migrations, and
  `unitOfWork`.
- `lib/domains/resources/resource_unit_of_work.dart` constructs the
  transaction-bound repositories and closes access after the callback.
- `lib/domains/resources/resource_query_service.dart` holds all view-facing
  reads and watches plus `PathMatcher`.
- `DownloadManagerViewModel`, `ReaderSettingsViewModel`,
  `SimilarVersesViewModel`, `ReaderAppBar`, `Drawer`, `GlossPopover`,
  `GlossPreview`, `ReaderChapterViewModel`, and `AudioService` consume
  `ResourceQueryService`.
- Tests share one in-memory Drift database between the database, unit of work,
  and query service, with setup writes through `unitOfWork`. View-facing fakes
  implement `ResourceQueryService`.

# Alternatives

- **Keep reads on `ResourceRepository` and add a separate write repository.**
  Leaves view models coupled to a repository type that also mutates the
  catalog, and keeps read and write surfaces in one place.
- **Keep repository read methods on the root repository.** Preserves the old
  read surface but allows callers to bypass the query service and makes the
  write boundary unclear.
- **Have `ResourceQueryService` delegate to repositories.** Adds a dependency
  on the write model and forces view reads through the unit of work, holding
  transactions open across UI observation.

# References

- [Unit-of-Work Pattern for Database Transactions](2026-11-25-unit-of-work.md)
- [Data Repositories](2026-12-25-data-repositories.md)
- [Domains and Features](2026-12-26-domains-and-features.md)
- `docs/ARCHITECTURE.md`
