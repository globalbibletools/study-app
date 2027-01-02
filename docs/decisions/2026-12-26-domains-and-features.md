# Domains and Features

- Date: 2026-12-26
- Status: In Review
- Supersedes: 2026-11-19-vertical-slices.md
- Superseded By: None

# Context

Vertical slices organized the tree by capability and put each capability's
data inside its slice. Practice exposed the flaw: this app's data is shared
by nature. One corpus — text, glosses, bibles, resources, plans — is read
and written by several capabilities, so "the slice that owns this data" was
usually arbitrary or wrong. Settings were the clearest case: the lexicon
setting is written by the reader's settings sheet and read by word details;
pushing ownership into either slice couples the two. The migration stalled
wherever ownership was genuinely plural, which is why `lib/ui/`,
`lib/services/`, and slice-local `data_access/` directories still exist.

The repository-first model ([Data
Repositories](2026-12-25-data-repositories.md)) already moved the boundary:
repositories are shared singletons and the coupling point for observing
data; services and view models became optional layers. But the tree still
splits one subject area across three homes — `lib/data/` for repositories,
`lib/services/` for shared services, and slice-local `data_access/` — and
the vertical-slices record still claims slice-owned state, contradicting
`ARCHITECTURE.md`.

This record reorganizes the tree around where ownership actually resides.

# Decisions

1. **Two top-level groups: `lib/domains/` and `lib/features/`.** A domain
   is one subject area of the app's data: repository, service, and models
   together in `lib/domains/<domain>/`. A feature is a capability's
   presentation: views, components, templates, and view models in
   `lib/features/<feature>/`. `lib/app/` is the composition root.

2. **Domains fuse data and rules.** A domain's repository and service live
   in one directory, not split across `data/` and `services/` trees:
   schema and business rules change together, and the unit of work binds
   them. `lib/data/` and `lib/services/` dissolve into per-domain
   directories.

3. **Domains are shared and never import features.** Ownership over data
   resides in the domain, not in whichever consumer happens to trigger a
   change. Starting a reading session is invoked from several places; what
   happens when a session begins belongs to `ReadingSessionService`.
   Features are consumers. A feature is never the interface to data
   another feature needs.

4. **Features own interaction state only, and contain no databases.**
   Selection, scroll, pending work, panel state — state that exists for
   the duration of an interaction. Persisted data lives in a domain. Data
   needed by two features is domain data by definition and is promoted
   down, never shared feature-to-feature. Settings are the canonical
   promotion: the lexicon setting is written by reader's settings sheet
   and read by word details, and neither feature knows the other.

5. **Cross-feature coupling is composition, not data.** A feature may
   render another feature's widgets (paired with their own view models)
   and use globally registered view models for app-level coordination —
   `MessengerViewModel`, `ReadingSessionViewModel`, the audio player. It
   may not touch another feature's local view models outside their paired
   widgets, nor reach into another feature for data.

6. **Import boundaries are checkable from the path.** Nothing in
   `domains/`, `design/`, `common/`, or the foundations imports from
   `features/` or `app/`. Nothing in `domains/` imports from `design/`.
   `app/` is imported only by `main.dart` and tests. Domains may import
   other domains sparingly (`gloss` and `bible_translation` depend on
   `resources`); import cycles among shared references remain prohibited.
   Within `features/`, cross-feature imports are composition only.

7. **Reads are open, writes are owned.** Restated from [Data
   Repositories](2026-12-25-data-repositories.md) as the boundary between
   the groups: any view model may query any repository or read-only query
   service, and widgets may read the read surface for simple presentation.
   Writes go through the
   owning domain's service — or, when the data carries no rules beyond
   storage, through the data object itself (`Setting.set`).

8. **Read models split by shape.** Canonical queries and canonical models
   — a domain's answer to a question about its own data, like
   `VerseReadState` — live in the domain. Consumer-shaped projections:
   joins across domains, or shapes that exist to feed one feature's
   views — live in the consuming feature. This dissolves slice-local
   `data_access/` directories: canonical parts move to the domain,
   consumer-shaped parts to the feature.

9. **The service locator splits.** The `getIt` instance is shared
   infrastructure in `common/`; `setupServiceLocator` — which imports
   everything to register it — is composition and lives in `app/`.
   Domains resolve shared references without importing the composition
   root.

10. **Migration stays incremental.** Directories move as they are worked
    on; there is no big-bang reorganization. The mapping in
    `ARCHITECTURE.md` governs where moved code lands.

# Implementation Notes

- Target layout, with the initial domain and feature sets:

  ```
  lib/
    main.dart            entry point
    app/                 composition root: app state, messaging, app
                        guide, setupServiceLocator
    domains/             data + rules; shared; no feature knowledge
      settings/          settings repository, Setting, migrations
      original_text/     hebrew-greek repository, grammar, navigation
      gloss/             gloss repository and service
      bible_translation/ bible repository and service
      resources/         resource model, catalog, downloads, acquisition
      lexicon/           lexicon repository and meanings
      reading_plans/     plan and session repositories, queries, services
      audio/             timing database, playback service
    features/            presentation; interaction state only
      reader/  word_details/  search/  reading_plans/  reading_session/
      audio_player/  home/  settings/  about/  downloads/  changelog/
    design/              shared presentation foundation
    common/              Reference, cross-cutting models, getIt, utilities
    logging/  asyncutils/  rxutils/  l10n/
  ```

- `lib/data/` and `lib/services/bible|gloss|hebrew_greek|settings/` become
  the `bible_translation`, `gloss`, `original_text`, and `settings`
  domains.
- `lib/resources/` splits: data and services to `domains/resources/`,
  `ui/` to `features/downloads/` (the acquisition prompt is rendered from
  anywhere, which is legal composition).
- `lib/reading_plan/` splits: `data_access/`, models, and services to
  `domains/reading_plans/`; its UI splits by ownership. Everything reached
  from the plans bottom sheet — the sheet and its view model, cards,
  plan detail, edit, book list, day log, backup/restore, confirm dialogs,
  calendar, and progress circle — goes to `features/reading_plans/`.
  `ReadingSessionViewModel` (with its chapter view model), the HUD, the
  book-completed and goal-reached overlays, and confetti go to
  `features/reading_session/`. `ReadingSessionViewModel` stays a globally
  registered view model living in `features/reading_session/`;
  `reading_plans` may import it for composition.
- `lib/word_study/data_access/lexicon_database.dart` becomes
  `domains/lexicon/`: it is registered, resource-backed data and follows
  the bible and gloss pattern even with a single feature consumer.
- Word-study presentation splits by capability into two features:
  `lib/features/word_details/` owns the tapped-word lookup
  (`WordStudyViewModel` and `WordStudyBottomSheet`);
  `lib/features/search/` owns text search and occurrence search
  ("similar verses") — their view models, views, components, and
  `VerseResult`. The only cross-feature seam is
  `SimilarVersesPage.navigateTo`: `word_details` may import and call it;
  `search` must not import `word_details`.
- `lib/audio/` splits by the same rule: the timing database and playback
  service to `domains/audio/`; the player UI and view model to
  `features/audio_player/` (the player view model is globally registered
  playback coordination).
- `lib/ui/` becomes the `home`, `settings`, and `about` features.
  `GlossPopover`, `GlossPreview`, and `sparkle_icon` become
  `features/gloss_preview/`; `resource_language_text_direction` moves to
  `domains/resources/`, and `stream_dialog_host` to `design/components/`.
- `lib/services/logging/` becomes the `lib/logging/` foundation; the
  database factory moves under `common/`; `service_locator.dart` splits
  per decision 9.
- `lib/common/bible_navigation.dart` and `word.dart` move to
  `domains/original_text/`. `book_name.dart` and `Reference` stay in
  `common/` for now.
- Gloss follows the bible pattern when next worked: repository with typed
  missing errors, acquisition-and-retry in the service. The move and the
  refactor are separate steps.
- Tests mirror the path: `test/domains/<domain>/` and
  `test/features/<feature>/`; `test/data/` moves with its repositories.
- `ARCHITECTURE.md`'s vertical-slices section is replaced by
  domains-and-features; this record supersedes
  [Vertical Slices](2026-11-19-vertical-slices.md) wholesale. What
  survives from it — feature directories, composition rules, incremental
  migration — is restated here and in `ARCHITECTURE.md`.

- Amended 2026-12-31: the corpus is one domain, `lib/domains/bible_core/`,
  holding the immutable corpus query services (`BibleQueryService`,
  `GlossQueryService`, `LexiconQueryService`, `OriginalTextQueryService`),
  their models, and navigation; the earlier provisional split into separate
  `original_text`, `gloss`, `bible_translation`, and `lexicon` domains is
  superseded. See [Query Services](2026-12-31-query-services.md).

- Amended 2027-01-02: the app guide now lives in `lib/features/app_guides/` as
  a globally registered view model (`AppGuidesViewModel`) plus presentation;
  its persisted guide flags remain in the `settings` domain.

# Alternatives

- **Keep the flat layout (`lib/data/` + `lib/services/` + slices).** One
  subject area still lives in three homes, and `lib/services/` remains a
  layer-named bucket that erodes ownership — it currently mixes logging,
  settings, gloss, text, and the app guide with no ownership signal.
- **Layer-first `data/`, `services/`, `features/`.** Splits one concept
  across three trees; a change to one subject touches distant directories.
  Already discarded in [Vertical
  Slices](2026-11-19-vertical-slices.md) and not revived.
- **Vertical slices as originally decided.** Superseded: shared data does
  not fit slice ownership, and the migration stalled exactly where
  ownership was plural (settings).
- **Modular packages (`packages/<domain>/`).** The enforcement endgame —
  illegal imports become analyzer errors — but premature before surfaces
  are narrowed. Revisit after the surface-area goal in `ARCHITECTURE.md`.
- **Forbid cross-domain imports.** Rejected: gloss and bible legitimately
  depend on resources. Sparse domain-to-domain imports are the honest
  model; cycles stay prohibited.
- **Ban cross-feature imports entirely.** Rejected: reader hosts the
  audio player and renders word study's popup. Composition is legitimate;
  data access is the boundary that matters.

# References

- `docs/ARCHITECTURE.md`
- [Data Repositories](2026-12-25-data-repositories.md) — repository rules
  this record relocates but does not change
- [Per-Field Reactive Settings Repository](2026-12-26-settings-repository.md)
- [Four-Layer Architecture](2026-11-18-four-layer-architecture.md)
- [Vertical Slices](2026-11-19-vertical-slices.md) — superseded
- `docs/DOMAIN.md`
