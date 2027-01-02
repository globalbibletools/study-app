# Architecture Decision Records

* 2027-01-01 [Reading Plans on a Shared Drift Database](2027-01-01-reading-plan-drift-database.md) [In Review]
* 2026-12-31 [Query Services](2026-12-31-query-services.md) [In Review]
* 2026-12-30 [Resource Query Service and Write Repositories](2026-12-30-resource-query-service.md) [In Review]
* 2026-12-29 [Observable Audio Chapters](2026-12-29-observable-audio-chapters.md) [In Review]
* 2026-12-29 [rxDart Stream Composition](2026-12-29-rxdart-stream-composition.md) [In Review]
* 2026-12-29 [Audio Query Service](2026-12-29-audio-query-service.md) [In Review]
* 2026-12-28 [Serialized Commands Mixin](2026-12-28-serialized-commands-mixin.md) [In Review]
* 2026-12-28 [View Model Subscriptions](2026-12-28-view-model-subscriptions.md) [In Review]
* 2026-12-27 [Resource Handles and File-change Callbacks](2026-12-27-resource-file-holder-callbacks.md) [In Review]
* 2026-12-26 [Domains and Features](2026-12-26-domains-and-features.md) [In Review]
* 2026-12-26 [Per-Field Reactive Settings Repository](2026-12-26-settings-repository.md) [In Review]
* 2026-12-25 [Data Repositories](2026-12-25-data-repositories.md) [In Review]
* 2026-12-23 [Centralized Resource Acquisition](2026-12-23-centralized-resource-acquisition.md) [In Review]
* 2026-12-23 [Word Study Bottom Sheet](2026-12-23-word-study-bottom-sheet.md) [In Review]
* 2026-12-23 [Reading Plan Bottom Sheet and Dialog Pages](2026-12-23-reading-plan-bottom-sheet-and-dialog-pages.md) [In Review]
* 2026-12-21 [Word Study and Preview on the Root Navigator](2026-12-21-word-study-and-preview-on-root-navigator.md) [In Review]
* 2026-11-28 [Typography System](2026-11-28-typography-system.md) [In Review]
* 2026-11-27 [Design Token Mechanism](2026-11-27-design-token-mechanism.md) [In Review]
* 2026-11-27 [Shared Design Foundation](2026-11-27-shared-design-foundation.md) [In Review]
* 2026-11-27 [Single-Constructor Dependency Resolution](2026-11-27-single-constructor-resolution.md) [In Review]
* 2026-11-27 [Release Versioning](2026-11-27-release-versioning.md) [In Review]
* 2026-11-26 [In-App Changelog](2026-11-26-changelog.md) [In Review]
* 2026-11-25 [Serialized View Model Commands](2026-11-25-serialized-view-model-commands.md) [In Review]
* 2026-11-25 [Unit-of-Work Pattern for Database Transactions](2026-11-25-unit-of-work.md) [In Review]
* 2026-11-23 [App-Level Ephemeral Messages](2026-11-23-ephemeral-messages.md) [In Review]
* 2026-11-19 [Vertical Slices](2026-11-19-vertical-slices.md) [Superseded]
* 2026-11-18 [Cancel-and-Replace Cancellation](2026-11-18-cancel-and-replace.md) [Superseded]
* 2026-11-18 [Four-Layer Architecture](2026-11-18-four-layer-architecture.md) [Accepted]
* 2026-11-18 [Reactivity Patterns](2026-11-18-reactivity-patterns.md) [Accepted]
* 2026-11-18 [Dependency Injection](2026-11-18-dependency-injection.md) [Superseded]
* 2026-11-18 [N-1 Flutter Upgrade Strategy](2026-11-18-flutter-upgrade-strategy.md) [Accepted]

## Scope

Decision records are for **app-wide architecture decisions only**: patterns,
conventions, or trade-offs that apply across multiple domains/slices or that
someone must understand before working anywhere in the codebase.

## Guidelines

- One decision per file.
- Use the template.md as the decision template
- Name the file timestamp-decision-name.md
- Never silently rewrite an accepted decision.
- Supersede decisions rather than deleting them.
- Reference related decisions.
- Decisions start out as in review until they have been approved
- List decisions in the index from newest to oldest
