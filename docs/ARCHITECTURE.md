# Architecture

How the app's code is organized and how data flows through it. This
document governs how code *should* be written; the codebase does not fully
conform yet. When making a change, move code toward this document, and when
a rule here conflicts with reality, flag it and fix the doc or the code.

## Layers

The app is built around shared data access at the bottom: repositories for
mutable data and query services for immutable corpus data. Services and view
models are optional layers above them:

```
Widget ──┬──▶ ViewModel (optional) ──┬──▶ Service (optional) ──▶ Repository
         │                            ├──────────────────────────▶ QueryService
         └────────────────────────────┴──▶ Repository / QueryService
   ▲                                                                 │
   └────────────── listenables / streams / return values ────────────┘
```

A layer may call any layer below it; optional layers are skipped when a
feature does not need them. Calls flow one way, down. Reactivity flows back
up: repositories and services announce changes, upper layers subscribe. Query
services are read-only and expose no reactive surface. Nothing ever calls up
the stack.

Each layer has a distinct *reason to change*, which is the practical test
for whether code belongs in it:

- **Repository** changes when the shape of mutable data changes.
- **QueryService** changes when the shape of immutable corpus data or its
  queries change.
- **Service** changes when business rules for how data changes change.
- **ViewModel** changes when the interaction or state separation changes.
- **Widget** changes when the visuals change.

If a change to a business rule forces edits in a widget file, or a visual
change forces edits in a repository or query service, a boundary is wrong. A
view model is warranted only when separating state from the UI adds value; a
service only to encapsulate business logic for how data changes. A pass-through
layer is not warranted.

### Repository

Abstracts a data model, not a database file. It owns its backing storage
details — opening database handles, running queries, translating rows into
domain models — and exposes queries keyed by data ids or parameters. The
full decision is [Data Repositories](decisions/2026-12-25-data-repositories.md).

- Knows: its own storage and schema, its own domain models, and shared
  foundations it depends on (for example `ResourceService`). It may expose
  reactive data through Flutter's *foundation* reactivity types
  (`ChangeNotifier`, `ValueNotifier`, `Stream`) when the data can change.
- Does not know: business rules, services, view models, widgets, navigation,
  or *why* anyone wants the data.
- Read repositories or read-only query services are process singletons
  registered in the service locator. Transaction-bound write repositories are
  constructed inside a database's unit of work and cannot be obtained outside
  it. Shared data is the coupling point for data changes, and any view model
  or widget may depend on the read surface.
- The read surface defines how data is observed; services define how data is
  mutated. Repositories and query services are the home for state several views
  depend on. Immutable corpus data belongs in a QueryService instead; mutable
  stores add streams or listenables when they need them.
- Never acquires downloads or prompts. A resource-backed repository asks the
  resource subsystem where available data lives and throws a typed missing
  error when it is absent. Callers that need a missing resource acquire
  through `ResourceService` and retry, per [Centralized Resource
  Acquisition](decisions/2026-12-23-centralized-resource-acquisition.md).

Services get atomic access through a **unit of work**. A unit of work's
static `run` method (for example `ReadingPlanUnitOfWork.run`) takes the
domain's database, ensures it is open, runs a closure inside one transaction,
and hands it the domain's transaction-bound repositories. Success commits; a
throw rolls back; there is no manual commit. Transaction-bound repositories
never open transactions of their own. Units of work never nest, because
databases have no nested transactions. Keep long-running external I/O
— manifest fetches, downloads, file operations, handle callbacks — outside the
transaction, and notify listeners only after it commits. The database exposes
no unit-of-work method, so its file imports nothing from the unit of work and
the dependency runs one way. A database may keep
writes behind the unit of work and expose a separate read-only query service
for view-facing reads and watches (resources and reading plans are the current
examples); the query service reads the shared database directly and never
depends on the repositories or the domain service.

Repositories are never disposed, but a registry-style repository owns the
lifetime of its backing handles: it opens them on demand, shares pending
opens, and closes them when the data source changes, waiting for in-flight
queries to release before closing. Long-lived resource-file handles are
registered with the resource subsystem so deletion or replacement waits for
the handles to close before touching the file; see [Resource Handles and
File-change Callbacks](decisions/2026-12-27-resource-file-holder-callbacks.md).

### QueryService

Read-only query role over immutable corpus data in `bible_core`: bible
translations, glosses, lexicon entries, and the original-language text. It
owns its backing database handles, ships query code, translates rows into
domain models, and exposes read methods keyed by data ids or parameters — but
it has no writes, no `unitOfWork`, and no reactive surface. It is distinct
from `Repository` (mutable storage, unit-of-work transactions, shared reactive
state) and from `Service` (mutation business rules). The full decision is
[Query Services](decisions/2026-12-31-query-services.md).

- Knows: its own storage and schema, its own domain models, and shared
  foundations it depends on (for example `DatabaseRegistry` and
  `ResourceService`).
- Does not know: business rules, services, view models, widgets, navigation,
  or *why* anyone wants the data.
- Is a process singleton registered in the service locator. Query services are
  shared, not feature-owned, and anything — widgets, view models, or services
  — may depend on them.
- Never acquires downloads or prompts. A resource-backed query service asks
  the resource subsystem where available data lives and throws a typed missing
  error when it is absent. Callers that need a missing resource acquire
  through `ResourceService` and retry, per [Centralized Resource
  Acquisition](decisions/2026-12-23-centralized-resource-acquisition.md).
- Is never disposed. Like a registry-style repository, it owns the lifetime of
  its backing handles: it opens them on demand, shares pending opens, and
  closes them when the data source changes, waiting for in-flight queries to
  release before closing. Long-lived handles are registered with the resource
  subsystem per [Resource Handles and File-change
  Callbacks](decisions/2026-12-27-resource-file-holder-callbacks.md).

### Service

Optional layer that encapsulates business rules for how data changes: what
counts as a book being complete, whether a gloss exists yet and what should
happen when it does not.

- Knows: repositories, query services, shared foundations, and other services
  (few).
- Does not know: widgets, view models, navigation, `BuildContext`,
  `GlobalKey` — anything from the UI world.
- Exists only when there is mutation or coordination logic to encapsulate.
  Without such rules, callers use the repository or query service directly.

Services define mutation and orchestration on top of repositories and query
services. When a service exposes resource-backed data, it may catch the
repository's or query service's typed missing error, acquire through the
resource subsystem, and retry once, per [Centralized Resource
Acquisition](decisions/2026-12-23-centralized-resource-acquisition.md).
Without such business rules, view models query the repository or query service
directly and acquire missing resources themselves. Services may cache data
when it improves performance, but repositories remain the owner of shared data
state. Services talk to view models only through return values and streams; a
service never receives a view model.

### ViewModel

Optional layer that holds local application and UI state, translates user
intent into service, repository, or query service calls, and exposes the
results in a form widgets can subscribe to cheaply and precisely.

- Knows: repositories, query services, services, references, domain models,
  and Flutter's *foundation* reactivity types (`ChangeNotifier`,
  `ValueNotifier`, `Stream`).
- Does not know: the widget tree. No `BuildContext`, no `GlobalKey`, no
  widgets. It exposes state; it does not decide where or how it is drawn.
- Owns local view state. State that other views or features depend on
  belongs in a repository, not a view model.

A view model is where async gets tamed. Mutating work becomes serialized
commands, and read results become guarded updates: completion is checked
against the current state, and stale answers from abandoned loads (fast
chapter switches, closed panels) must never overwrite fresh ones. Use the
mechanisms described in [Asynchrony in view
models](#asynchrony-in-view-models).

View models may reference other view models, but only along the ownership
tree: a view model may know view models *above* it (its owner, an
app-scope view model) — never sideways. A page-scope view model depending
on a sibling page-scope view model is a sign the shared state belongs in a
repository.

Lifetime follows the page that owns it: created with the page, disposed
with the page, and self-cleaning — a view model cancels its own
subscriptions and disposal is safe even with async work in flight.

### Widget

Renders what a view model, repository, or query service exposes and forwards
user gestures.

- Knows: repositories, query services, services, its view model when it has
  one, theming, l10n, layout, animations.
- Does not know: databases, storage details, or any decision logic beyond
  "if this flag, show that".
- Never owns data. A `StatefulWidget`'s mutable fields hold transient
  widget-local concerns (scroll controllers, animation controllers), never
  domain data.

When a widget owns a local view model, it also constructs and disposes it;
a widget disposing something it did not construct is a layering violation.
Widgets may read repositories and query services directly for simple
presentation without a view model. They subscribe with `ListenableBuilder` /
`ValueListenableBuilder`, scoped as narrowly as possible, and never use
`setState` to propagate data changes upward or sideways.

## Domains and features

Layers answer "what kind of code is this?"; the tree answers "where does
ownership live?" Ownership splits in two, and each kind gets a top-level
group:

- A **domain** owns a subject area of the app's data: its repository or query
  service, its service, and its models together in `lib/domains/<domain>/`.
  Domains are shared, hold all persisted state and business rules, and never
  know about features.
- A **feature** owns a capability's presentation: views, components,
  templates, and view models in `lib/features/<feature>/`. A feature owns
  interaction state — selection, scroll, pending work, panel state — and
  nothing else.

The rules are recorded in [Domains and
Features](decisions/2026-12-26-domains-and-features.md). The `bible_core`
domain holds the immutable corpus query services — `BibleQueryService`,
`GlossQueryService`, `LexiconQueryService`, and `OriginalTextQueryService` —
and their models and navigation; see [Query
Services](decisions/2026-12-31-query-services.md).

Data needed by two features is domain data by definition. When a second
feature starts reading a feature's state, the state moves down into a
domain rather than being shared feature-to-feature. Settings are the
canonical promotion: the lexicon setting is written by the reader's
settings sheet and read by word details, and neither feature knows the
other.

Ownership over what data *means* resides in the domain, not in whichever
feature happens to trigger a change. Starting a reading session is
invoked from several places; what happens when a session begins belongs
to `ReadingSessionService`. Features are consumers.

### Directory layout

```
lib/
  main.dart            entry point
  app/                 composition root: app state, app-level
                      coordination (messaging, app guide),
                      setupServiceLocator
  domains/             data + rules; shared; no feature knowledge
    bible_core/        corpus query services and models
    settings/  resources/  reading_plans/  audio/
  features/            presentation; interaction state only
    gloss_preview/  reader/  word_study/  reading_plans/  reading_session/
    audio_player/  home/  settings/  about/  downloads/  changelog/
  design/              shared presentation foundation
  common/              Reference, cross-cutting models, getIt
  logging/  asyncutils/  rxutils/  l10n/
```

A domain directory holds its repository or query service (or database, until
it is repository-ized), its service, and its models. A feature directory holds
its presentation. Imports use `package:gbt/...` so files do not depend on
their physical depth. Widget files are named after their primary class
without a `_widget` suffix; non-widget roles keep their `_repository`,
`_query_service`, `_service`, and `_view_model` suffixes.

The service locator splits: the `getIt` instance is shared infrastructure
in `common/`, while `setupServiceLocator` — which imports everything to
register it — is composition in `app/`. Only `main.dart` and tests import
from `app/`.

Shared foundations stay outside both groups: `lib/design/` for
presentation, `lib/common/` for cross-cutting models and utilities,
`lib/logging/`, `lib/asyncutils/`, `lib/rxutils/`, and `lib/l10n/`.

### Import boundaries

The lower boundary is checkable from the import path alone:

- Nothing in `domains/`, `design/`, `common/`, or the foundations imports
  from `features/` or `app/`.
- Nothing in `domains/` imports from `design/` — domains have no
  presentation.
- `domains/` may import other domains sparingly (`bible_core`
  query services depend on `resources`); import cycles among shared references
  remain prohibited.

Within `features/`, cross-feature imports are composition only: rendering
another feature's widgets and using globally registered view models. A
feature may not touch another feature's local view models outside their
paired widgets, nor reach into another feature for data — shared data
goes through a domain.

### State ownership

Most state stays local. A local view model is paired with the widget that
constructs, owns, disposes, and uses it; no other feature reaches into
it.

Shared state lives in a domain repository, never in a view model —
including globally registered ones. View models must not own state other
views depend on. Globally registered view models are reserved for app-level
UI coordination and events — `MessengerViewModel`,
`ReadingSessionViewModel` in `features/reading_session/`, the audio
player — and the domain data they mirror stays owned by the domain
repository. Their changes go through
their methods, per [Who writes](#who-writes).

### Reads, writes, and read models

Repositories and query services are the read surface: any view model may query
any repository or query service, and widgets may read repositories and query
services directly for simple presentation. In a write-split domain such as
resources, `ResourceQueryService` owns all view-facing reads and watches while
the repositories are write models reached only through
`ResourceUnitOfWork.run`. Writes go through the owning domain's service —
or, when the data carries no rules beyond storage, through the data object
itself (`Setting.set`). `SettingsRepository` is the canonical case: each setting
is a public `Setting<T>` listenable whose `set`/`clear` persist optimistically
through the repository; see [Per-Field Reactive Settings
Repository](decisions/2026-12-26-settings-repository.md).

Repositories and query services answer questions about their own data in
canonical shapes; `VerseReadState` is the reading-plans domain's answer to
"is this verse read" and stays in the domain. Consumer-shaped projections —
joins across
domains, shapes that exist to feed one feature's views — live in the
consuming feature. This is the rule for former slice-local `data_access/`
directories: canonical queries and models move into the domain;
consumer-shaped read models move into the feature.

### Foundations

Domains integrate a subject area's data and rules; foundations integrate
a consistent pattern across all of them. Presentation has one:
`lib/design/` holds tokens at its root (theme
construction, constant classes, extensions) plus three widget groups:
`elements/` for atoms, `components/` for molecules and organisms, and
`templates/` for shared layouts (page scaffolds, dialog chrome). Chrome and
navigation helpers that compose into a view are `components/`.
Generic components may be pre-extracted there before a second feature
needs them, so the foundation is discoverable; domain-specific widgets
stay in the feature that owns the domain even when other features render
them.
Features organize their presentation the same way: `components/` (domain
components), `templates/` (domain layouts reused by several views), and
`views/` (concrete pages, dialogs, bottom sheets). Foundation components
are purely presentational: data and callbacks in, no `getIt`, services, or
view models. The full rules are in
[Shared Design Foundation](decisions/2026-11-27-shared-design-foundation.md).

### Surface area

Keep the surface area of a domain and a feature small. This is a design
goal, not an enforcement rule yet. The first phase is organization and
ownership; narrowing public interfaces so coupling can be controlled
comes later. When in doubt, expose intent through a domain's service
methods, a repository, a query service, or a global view model rather than
widening what may cross a boundary.

### Migration

Directories move when they are worked on; there is no big-bang
reorganization. Slice-local `data_access/` directories are transitional and
follow [Reads, writes, and read models](#reads-writes-and-read-models):
canonical queries move into the domain, consumer-shaped read models into the
feature. The initial mapping:

- `lib/data/` and `lib/services/bible/`, `gloss/`, and `hebrew_greek/`
  become the `bible_core` domain; `lib/services/settings/` becomes the
  `settings` domain.
- `lib/resources/` splits: data and services become
  `lib/domains/resources/`; `ui/` becomes `lib/features/downloads/`.
- `lib/reading_plan/` splits: `data_access/`, models, and services become
  `lib/domains/reading_plans/`; its UI splits by ownership into
  `lib/features/reading_plans/` (the bottom sheet and the views, dialogs,
  and components reached from it) and `lib/features/reading_session/`
  (the globally registered `ReadingSessionViewModel`, HUD, and overlays).
  `reading_plans` may import the session view model for composition.
- `lib/word_study/data_access/` becomes `lib/domains/bible_core/`.
- `lib/audio/` splits: the timing database and playback service become
  `lib/domains/bible_core/`; the player UI and view model become
  `lib/features/audio_player/`.
- `lib/ui/` becomes the `home`, `settings`, and `about` features; its
  strays land by ownership — `GlossPopover`, `GlossPreview`, and
  `sparkle_icon` in `features/gloss_preview/`, text-direction helpers in
  `domains/resources/`, generic widgets in `design/components/`.
- `lib/services/logging/` becomes `lib/logging/`; the database factory
  moves under `common/`; `service_locator.dart` splits as described
  above.
- `lib/common/bible_navigation.dart` and `word.dart` move to
  `lib/domains/bible_core/`; `book_name.dart` and `Reference` stay in
  `common/` for now.
- `bible_core` is one domain holding the bible translation, gloss, lexicon,
  and original-text query services and models; see [Query
  Services](decisions/2026-12-31-query-services.md).

Tests mirror the path: `test/domains/<domain>/` and
`test/features/<feature>/`; `test/data/` moves with its repositories.

## Dependency injection

- Dependency injection exists for **shared references**: repositories,
  query services, services, and global view models.
- These are things whose lifetime is the process and which several parts of the
  app need. These objects should not be disposed.
- Register shared references in the service locator.
- Global view models are eagerly initialized because they are global app state.
- Other non-critical references like services, repositories, and query
  services can be lazy initialized for faster startup.
- Widgets are never registered as shared references.
- Import cycles among shared references are prohibited.
- Declare shared references at the top of the class or static function,
  for example `final _planService = getIt<ReadingPlanService>();`.
- Tests can seed fake versions of shared references to isolate a feature
  or domain. `getIt.reset()` is necessary after each test.

## Reactivity

The principle: balance rerender performance against ergonomics. Both halves
matter — a pattern that rebuilds the smallest possible subtree but spreads
boilerplate across every screen is not a win. A rebuild costs

    frequency x audience

where frequency is how often a change fires and audience is how much subtree
rebuilds per notification. Rebuilding a view a few times a second is cheap;
rebuilding it every frame is not; rebuilding many screens on every change is
not.

### The three tools

- **`ChangeNotifier`** — the default for view models. One notifier for a
  cohesive batch of state that changes together, one `ListenableBuilder` per
  screen region. Use for state that changes at human interaction frequency,
  not frame frequency.
- **`ValueNotifier`** — a per-field escape hatch *within* a view model, used
  when one field changes much more often than the rest (scroll sync, audio
  position, animation-adjacent state). Its job is to carve the audience down
  to the subtree that actually cares.
- **`Stream`** — for events with no meaningful "now". Use when the current
  value is not needed and subscribers only care about what happens after
  they subscribe. These should be less common than state notifiers. (Example:
  `ReaderViewModel.hardNavigation` is a command, not a state — nobody
  needs to ask "what is the current hard navigation?".)

The discriminator between state and event: if a late subscriber must see the
current value to render correctly, it is state — notifier. If it only cares
about future occurrences, it is an event — stream.

### Decision procedure

Start boring, demote on evidence:

1. Default the whole view model to a `ChangeNotifier`.
2. When a field starts changing at frame-ish rates, promote that field to a
   `ValueNotifier` and shrink the `ListenableBuilder` around its consumers
   to the smallest subtree that needs it.
3. Never promote speculatively — the split is justified by an observed
   rebuild storm, not a predicted one.

Guard every notification: `notifyListeners()` and `value =` fire only when
the value actually changed. For discrete values, equality checks; for
continuous values, a tolerance. `ReaderViewModel` dropping position
updates within a tolerance is the canonical example.

If one `ChangeNotifier` has listeners across many unrelated screens, that is
a cohesion problem before it is a notifier-choice problem: the view model is
probably holding several unrelated kinds of state and should be split.
Splitting the view model fixes the audience; a per-field `ValueNotifier`
only narrows who hears about one field.

### Who writes

View model state is written only by the view model. All changes go through
view model methods, where guards, persistence, and side effects live in one
place. Repository state is written only through repository methods or through
services that own the mutation rules. (There are violations of this in the
code today to be addressed.)

Widgets are given **`ValueListenable`**, never `ValueNotifier`. The read
side is public; the write side stays inside the owner of the state.
`ChangeNotifier` view models and repositories are inherently read-only to
widgets, since their state changes only through methods.

### Streams across layers

Repositories and services announce changes through streams or listenables
rather than callback registries. Repositories define how their mutable data is
observed; immutable query services expose no reactive surface, while
`ResourceQueryService` watches the mutable resource catalog. Upper layers may
consume a read surface stream and republish it as notifier state, or map it
into a new stream.

A widget may subscribe directly to a repository listenable or stream when
no view model state is needed. It does not subscribe to a service stream
directly — a service change that drives UI should be exposed as view model
state. View models own their subscriptions: every subscription and notifier
is disposed with the view model, and streams used for events are broadcast.
View models track and cancel subscriptions through `SubscriptionMixin`
(`lib/rxutils/subscription_mixin.dart`), calling `disposeSubscriptions()`
from their own disposal path; see [View Model
Subscriptions](decisions/2026-12-28-view-model-subscriptions.md). Use
`deriveStream` with the view model's `SerialQueue` for state streams whose
initial value or error must be awaited during initialization. Compose streams
with `rxdart` operators rather than hand-rolled stream controllers and use
`switchMap` for watches whose key changes; see [rxDart Stream
Composition](decisions/2026-12-29-rxdart-stream-composition.md).

## Asynchrony in view models

Asynchronous work belongs to the view model and is serialized through
`SerialQueue` (`lib/asyncutils/serial_queue.dart`), usually via
`SerializedCommandsMixin` (`lib/asyncutils/serialized_commands_mixin.dart`).
Queue every async entry point that mutates view-model state or a shared resource
— commands, stream callbacks, resource callbacks, state refreshes. Pure reads
that cannot overlap, and UI-only state changes, skip the queue. Rationale and
alternatives are in [the queue decision
record](decisions/2026-11-25-serialized-view-model-commands.md) and [the mixin
decision record](decisions/2026-12-28-serialized-commands-mixin.md);

- Queue the command body in the public method; shared helpers stay private
  and unqueued. A queued body must not await another public queued method
  (it deadlocks on itself).
- Commands read state when they run, not when submitted; an earlier queue
  entry can make a later command a no-op.
- Fast commands made indempotent with `runCoaleseced` need no pending flag to
  block the UI. The rerender is not worth it, and the subsequent command will
  be dropped.
- Use `run` if you want each repeat action to be queued independently.
- If you want to prevent repeat actions from being queued, you have a few options
  - `runCoalesced` - repeat calls run once and share the same result. Use when
    you want all callers to be able to react to the result. Each call will be
    able to run side effects upon completion or failure
  - `runUnique` - repeat calls are dropped with [InFlightError]. Use when only
    the first caller should react to the result with side effects.
- Mix `SerializedCommandsMixin` into a `ChangeNotifier` view model to get
  protected `run`, `runCoalesced`, `runUnique`, `runDeferred`,
  `completeDeferred`, `commandQueue`, and `setState` helpers over one private
  queue.
- Dispose through the mixin: `dispose()` is synchronous and idempotent, closes
  the queue immediately, runs `disposeInputs()` for timers, subscriptions,
  observers, and external listeners that create new stimuli, then awaits the
  current command. After drain it sets the final teardown flag, runs
  `disposeResources()` for notifiers, controllers, child view models, and other
  state the in-flight command may touch, and calls `super.dispose()` once.
  `disposeAsync()` returns the same future for tests and owners.
- Tasks never check disposal state. The current in-flight task may still
  mutate state and notify through `setState` during drain; `setState` is blocked
  only after final teardown. Pending tasks complete with `SerialQueueClosed`
  and new submissions are rejected.
- `SerialQueue.close()` releases the current deferred task before awaiting
  idle so disposal cannot hang on `runDeferred`.

