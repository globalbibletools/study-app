# Query Services

- Date: 2026-12-31
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

The corpus data in `bible_core` — bible translations, glosses, lexicon entries,
and the original-language text — is immutable and read-only. Its classes were
named repositories under [Data Repositories](2026-12-25-data-repositories.md),
but the Repository role also carries mutable storage, `unitOfWork`
transactions, and shared reactive state. Corpus access has none of those: it
owns SQLite handles and exposes read queries, nothing else. The Repository
name blurs the distinction between mutable stores and read-only corpus
queries, and between those queries and mutation `Service` classes.

Combining the corpus into one `bible_core` domain also needs a name for this
read-only role that fits its actual responsibilities.

# Decisions

**QueryService is the read-only query role for immutable corpus data.**
`QueryService` lives in `bible_core` and owns its backing storage details:
opening database handles, running queries, and translating rows into domain
models. It exposes read methods keyed by data ids or parameters and never
writes, opens transactions or a `unitOfWork`, or exposes a reactive surface.

- It never acquires downloads or prompts. A resource-backed query service asks
  the resource subsystem where available data lives and throws a typed missing
  error when it is absent; callers acquire through `ResourceService` and retry.
- It is a process singleton registered in the service locator, shared rather
  than feature-owned. Anything — widgets, view models, or services — may
  depend on it.
- It is never disposed, but owns the lifetime of its backing handles: opening
  on demand, sharing pending opens, and closing on data-source changes after
  in-flight queries release, with handles registered with the resource
  subsystem.

**QueryService is distinct from Repository and Service.**

- **Repository** is mutable storage: it owns its data model, may expose shared
  reactive state, and provides atomic writes through `unitOfWork`.
- **Service** encapsulates business rules for how data changes and mutation
  orchestration.
- **QueryService** is read-only query access to immutable corpus data.

The suffix is `_query_service`. The four corpus classes are
`BibleQueryService`, `GlossQueryService`, `LexiconQueryService`, and
`OriginalTextQueryService`, with matching file names, tests, and fixtures.
Only these four classes become query services; repositories elsewhere
(`ResourceRepository`, `SettingsRepository`, reading-plan repositories) keep
the Repository role and name.

**`bible_core` is one domain.** The corpus's query services, models,
grammar helpers, and navigation live together in `lib/domains/bible_core/`.
The provisional split in [Domains and
Features](2026-12-26-domains-and-features.md) into separate `original_text`,
`gloss`, `bible_translation`, and `lexicon` domains is superseded: it is one
subject area whose models and queries are tightly coupled. `bible_core`
depends on the `resources` domain for database registries and resource lookup.

# Implementation Notes

- This is a pure rename of the four corpus classes and their tests, fixtures,
  fields, and local variables; query, storage, behavior, and sqflite code are
  unchanged.
- Gloss and lexicon model re-exports stay on their query-service files so
  existing imports continue to work.
- Service-locator registrations and `BibleNavigation.create` take
  `OriginalTextQueryService`.
- `docs/ARCHITECTURE.md` documents the QueryService role, layer diagram,
  directory layout, `_query_service` suffix, and import-boundary examples.
- Mutation business rules keep the `Service` role and suffix.
- Amended 2026-12-31: `resources` also exposes `ResourceQueryService` for
  view-facing reads and watches over its mutable catalog, while
  `ResourceRepository` remains a write model behind
  `ResourceDatabase.unitOfWork`; see [Resource Query Service and Write
  Repositories](2026-12-30-resource-query-service.md).

# Alternatives

- **Keep the Repository name for immutable corpus access.** Leaves mutable
  storage, unit-of-work transactions, and shared reactive state sharing a name
  with read-only queries, so callers cannot infer the contract from the role.
- **Put corpus queries on a mutation Service.** There are no mutation rules to
  encapsulate; a Service would misrepresent a read-only role and blur the
  mutation boundary.
- **Add a shared base class or interface.** The distinction is a role and
  naming convention, not runtime polymorphism; an abstraction would add
  coupling without a consumer.
- **Keep separate `original_text`, `gloss`, `bible_translation`, and
  `lexicon` domains.** Splits one corpus across four directories even though
  the query services share models, schemas, and navigation.

# References

- [Data Repositories](2026-12-25-data-repositories.md)
- [Domains and Features](2026-12-26-domains-and-features.md)
- [Centralized Resource Acquisition](2026-12-23-centralized-resource-acquisition.md)
- [Resource Handles and File-change Callbacks](2026-12-27-resource-file-holder-callbacks.md)
- `docs/ARCHITECTURE.md`
