# Data Repositories

- Date: 2026-12-25
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

Data access grew ad hoc across slices: services owned some database handles,
view models opened and closed handles for parallel translation queries, and
slice-local data access directories exposed storage details to their callers.
For bibles that meant separate SQLite files per translation leaked into
consumers, query code was duplicated, and handle lifetime depended on whichever
component happened to open the file.

The app is evolving from slice-owned data access toward a shared data
orientation. Repositories become the shared foundation for data models,
starting with `BibleRepository` as the first resident of `lib/data/`. This
record defines the rules for repositories and records the bible-specific
design.

# Decisions

**Repositories abstract a data model, not a database file.** Repositories live
in the shared `lib/data/` foundation and are process singletons registered in
the service locator. Anything — widgets, view models, or services — may depend
on them. A repository owns its backing storage details: opening handles,
running queries, and translating rows into domain models. Consumers call
queries keyed by data parameters or ids and never see files.

`BibleRepository` owns all bible access. All bible files share one schema, so
one set of queries serves every translation: `getChapter` and `getVerses` take
the bible id as a parameter.

**Repositories are shared, not slice-owned.** Shared state lives in
repositories, not in global view models. Services and view models are optional
layers: a service exists only to encapsulate business logic for how data
changes, and a view model only when separating state from the UI adds value.
Widgets and view models may call repositories directly. Repositories may depend
on shared foundations such as `ResourceService`.

**Repositories define observation; services define mutation.** Repositories are
the coupling point for data changes, so upper layers can subscribe without
knowing the storage behind them. Each repository exposes the observation its
data warrants: mutable stores can expose streams or listenables, while
immutable data needs none. Bible data is immutable, so `BibleRepository` has no
reactive surface and plain queries suffice; reactive surfaces for mutable
databases are tackled later per database. Services own mutations and business
rules on top of repositories.

**Repositories never acquire or prompt.** A resource-backed repository asks
the resource subsystem where available data lives and throws a typed
`ResourceMissingException` when it is absent. It never downloads or shows a
prompt. Availability is checked once by `ResourceService`: the repository
assumes the resolved path is usable, translates open or query failures caused
by a file that vanished after path resolution into `ResourceMissingException`,
and lets other database failures propagate so corrupt files are not mistaken
for downloadable resources.

**Bible handle lifetime uses one chained future per bible id with leases.** The
registry maps a bible id to one future entry that resolves to a handle slot or
to `null` while retiring and closing. Handles open on demand, concurrent opens
for one id share the pending future, different ids open independently, and
handles stay open for the process lifetime rather than being evicted.

Queries check out a lease on a handle. A resource change or delete event
retires the handle: new checkouts stop immediately, the handle closes only
after its active leases release, and new checkouts wait for retirement to
finish and then open the fresh handle. A pending open that races with an
invalidation closes its handle and its caller retries against the fresh entry.
A query failure retires the checked-out handle before surfacing or translating
the error. Handle invalidation uses registered resource handles so the
database closes before deletion or replacement; see
[Resource Handles and File-change Callbacks](2026-12-27-resource-file-holder-callbacks.md).

**Acquisition stays out of repositories.** `ResourceService` owns acquisition
state, prompts, decline caching, and in-flight deduplication. Repositories
never acquire or prompt, so callers remain free to choose how acquisition is
triggered. View models catch the repository's typed missing error, acquire
through `ResourceService`, and retry once; they also acquire explicitly before
changing a setting that selects a resource, such as the current Bible or a
parallel translation. There is no bible service: callers read the current
bible id from `SettingsRepository` and pass it to the repository. This
preserves
[Centralized Resource Acquisition](2026-12-23-centralized-resource-acquisition.md),
which this decision references rather than supersedes.

# Implementation Notes

- Amended 2026-12-26: repositories live in `lib/domains/<domain>/` per
  [Domains and Features](2026-12-26-domains-and-features.md); the
  repository rules in this record are unchanged.
- `lib/data/bible_repository.dart` was the first file in the shared data
  foundation. `lib/domains/gloss/gloss_repository.dart` mirrors its handle
  registry and replaces `GlossService`, returning only gloss text and the AI
  flag; text direction comes from `ResourceService`.
- Both repositories compose `lib/domains/resources/database_registry.dart`, which
  owns per-id shared pending opens, checkout leases, retirement on query
  failure, and `ResourceHandle` invalidation for resource-backed SQLite files.
- Queries take bible ids as parameters: `getChapter` takes one id, while
  `getVerses` takes a set of ids and returns per-bible verse maps.
- Registry state is one future entry per bible id that chains opens and
  retirements; the handle slot tracks checked-out leases and closes once the
  last lease releases.
- The old `lib/services/bible/bible_database.dart` is removed; its query code
  moves to the repository and its tests move to `test/data/`.
- `ReaderChapterViewModel` queries `BibleRepository` first and only acquires
  in response to the typed missing error, then retries once. It relies on
  `ResourceService` for in-flight acquisition deduplication. `ReaderViewModel`
  follows the settings `currentBible` setting and listens to bible resource
  changes directly to reload chapters or clear a removed bible setting.
- `SimilarVersesViewModel` watches bible resources and resolves language
  lookups through `ResourceQueryService`, and uses `ResourceService` only to
  acquire an explicitly enabled bible with `respectDeclineCache: false`. It
  keeps no per-bible handles or verse cache; open handles live behind the
  repository.
- A persisted parallel selection pointing at an unavailable bible is removed
  from settings silently when a query reports it missing, never prompting.
  Persisted selections are not eagerly re-checked at load. Explicitly enabling
  a translation, including from the parallel translations sheet, still prompts
  when acquisition is needed. The reader's main translation selection keeps
  its existing behavior.
- `docs/ARCHITECTURE.md` reflects the repository-first, optional-layer model
  this decision establishes. Amended 2026-12-30: the resources domain splits
  view-facing reads into `ResourceQueryService` and write repositories behind
  `ResourceDatabase.unitOfWork`; see [Resource Query Service and Write
  Repositories](2026-12-30-resource-query-service.md).

- Amended 2026-12-31: read-only queries over immutable corpus data move
  to the QueryService role, distinct from mutable repositories. The four
  `bible_core` classes formerly named `BibleRepository`, `GlossRepository`,
  `LexiconRepository`, and `OriginalTextRepository` are now
  `BibleQueryService`, `GlossQueryService`, `LexiconQueryService`, and
  `OriginalTextQueryService`; the repository rules in this record otherwise
  apply to mutable repositories. See [Query
  Services](2026-12-31-query-services.md).

# Alternatives

- **Reuse the old per-bible database wrapper from consumers.** Leaves open and
  close lifecycle in view models and keeps multiple query entry points.
- **Keep repositories slice-local.** Hides shared data behind slice ownership
  and forces callers to know which slice owns a model; shared state belongs in
  the common `lib/data/` foundation.
- **Require a service between widgets and data.** A pass-through service adds
  indirection without business rules; services are optional and exist for
  mutation logic, not as a mandatory read layer.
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
- **Serialize all queries behind one per-bible queue instead of leasing.**
  Prevents a close racing a query but blocks concurrent reads on one bible;
  leases let in-flight reads finish and close only after they drain.

# References

- [Centralized Resource Acquisition](2026-12-23-centralized-resource-acquisition.md)
- [Four-Layer Architecture](2026-11-18-four-layer-architecture.md)
- [Unit-of-Work Pattern for Database Transactions](2026-11-25-unit-of-work.md)
- [Single-Constructor Dependency Resolution](2026-11-27-single-constructor-resolution.md)
- `docs/ARCHITECTURE.md`
- `lib/data/bible_repository.dart`
