# Shared Bible Repository

- Date: 2026-12-25
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

Bible translations are separate SQLite files, one per downloaded bible. The
old service opened a single handle for the current bible and parallel
translation queries opened and closed their own handles in a view model. That
made multi-bible access an implementation detail leaking into every consumer,
duplicated query code, and tied handle lifetime to whichever component
happened to open the file.

All bible files share one schema. Consumers need a single shared way to query
any installed bible by id without owning database handles.

# Decisions

**One shared repository owns bible data access.** `BibleRepository` in
`lib/data/` is a singleton registered in the service locator. It abstracts
bible access behind queries that take a bible id, and one set of queries
serves every bible database because all bibles share the same schema.

**The registry opens handles on demand and keeps them open.** The repository
maps bible id to an open read-only handle. Concurrent opens for the same id
share one pending future; different ids open independently. Handles stay open
for the process lifetime rather than being evicted, and retire when a resource
change or delete event for that id arrives. Queries check out a lease on a
handle; retirement stops new checkouts immediately and closes the handle only
after its active leases release, so an in-flight query is never closed
underneath. New checkouts wait for retirement to finish closing and then open a
fresh handle. A pending open that races with an invalidation closes its handle
instead of handing it out, and a query failure retires the checked-out handle
before surfacing or translating the error.

**The repository depends on `ResourceService` directly.** It asks the
resource subsystem where an available bible lives and observes resource
changes. It never acquires and never prompts.

**Availability is checked once by `ResourceService`.** The resource subsystem
checks install state and file presence when resolving the local path, and the
repository assumes the path it receives is usable. The repository does not
repeat that check; it translates open and query failures caused by a file
that vanished after path resolution into `ResourceMissingException`, while
other database failures propagate so they are not mistaken for a downloadable
missing bible.

**Acquisition remains a service concern.** `BibleService` sits on top of the
repository, catches the missing error from the query, acquires through
`ResourceService`, and retries once, coalescing concurrent acquisitions per
bible id. This preserves
[Centralized Resource Acquisition](2026-12-23-centralized-resource-acquisition.md),
which this decision references rather than supersedes.

**No reactive surface.** Bible data is immutable; plain queries suffice.
Streams are reserved for mutable databases.

# Implementation Notes

- `lib/data/bible_repository.dart` is the first file in the shared `lib/data/`
  foundation.
- Queries take the bible id as a parameter: `getChapter` and `getVerses`.
- Per-bible registry state is one future entry that resolves to a handle slot
  or to `null` while retiring and closing. Opens and retirements chain onto that
  entry, so a reopen waits for the prior close and concurrent opens share one
  future. The handle slot tracks checked-out leases and closes once the last
  lease releases.
- The old `lib/services/bible/bible_database.dart` is removed; its query code
  and tests move to the repository and `test/data/`.
- `BibleService.getChapter` queries the repository first and only acquires in
  response to the typed missing error.
- Handle invalidation keeps using `ResourceService` resource-change listeners
  until pre-delete holder callbacks replace them for long-lived handles.

# Alternatives

- **Reuse the old per-bible database wrapper from consumers.** Leaves open and
  close lifecycle in view models and keeps multiple query entry points.
- **Introduce a separate `BibleNotAvailableException` wrapping
  `ResourceMissingException`.** Adds a parallel error hierarchy and forces
  services to translate between two types for the same missing-file condition.
- **Evict idle handles.** Useful only under memory pressure that read-only
  verse queries do not demonstrate; eviction adds policy without a present
  need. Pending-open dedupe already prevents duplicate opens for one id.
- **Check that the file exists in the repository before opening.** It repeats
  the resource subsystem's check and still leaves the race while the open is
  in flight; translating a vanished-file failure from open/query closes that
  gap.

# References

- [Centralized Resource Acquisition](2026-12-23-centralized-resource-acquisition.md)
- [Four-Layer Architecture](2026-11-18-four-layer-architecture.md)
- [Single-Constructor Dependency Resolution](2026-11-27-single-constructor-resolution.md)
- `lib/data/bible_repository.dart`
