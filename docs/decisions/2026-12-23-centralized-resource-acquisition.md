# Centralized Resource Acquisition

- Date: 2026-12-23
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

Downloadable resources (bibles, glosses) were acquired ad hoc by UI call
sites. Each caller owned the prompt, progress dialog, decline tracking, and
in-flight deduplication, while services only reported that a database was
missing through callbacks. This split business state across the UI layer and
forced widgets to coordinate acquisition before retrying service calls.

Acquisition will later be driven by auto-download settings and background
downloads. Services need one place to decide whether a resource is available
and request it, without depending on widgets or `BuildContext`.

# Decisions

**Services own acquisition state; UI is an injected function.** A narrow
`ResourceAcquisitionUi` function is injected into `ResourceService`. The
service owns catalog lookup, in-flight deduplication, and the decline cache.
The injected UI owns prompting, progress, cancellation, and error display,
returning acquired, declined, or failed. Services never see `BuildContext`.

**`ResourceService.acquireResource` blocks until available or decided.** It
returns when the resource is available and throws
`ResourceAcquisitionDeclinedException` or
`ResourceAcquisitionFailedException`; callers that do not distinguish outcomes
catch the base `ResourceAcquisitionException`. Unknown catalog entries fail
without prompting. Declines are cached for one hour per resource, every type
included; callers opt out of consulting the cache when they must always ask
(notably Bible acquisition). Failures are not cached so retries remain
possible.

**Read paths acquire on demand where they are called.** Reader view models query
`BibleRepository` directly and acquire a missing bible through
`ResourceService` before retrying; concurrent callers share the service's
in-flight acquisition future. The reader word popup queries `GlossRepository`,
acquires a missing gloss through `ResourceService`, and retries once, returning
no popup if acquisition fails or is declined. The reader settings gloss-language
picker acquires before committing the setting. Word study and similar verses
query `GlossRepository` without acquiring and show no gloss when it is missing.
Acquisition failures collapse into an unavailable outcome for views; the failure
message is shown once by the injected UI through `MessengerViewModel`.

**The injected UI lives at the app root.** The UI implementation resolves a
root `GlobalKey<NavigatorState>` installed on `MaterialApp` for dialogs and
localizations, and uses `DownloadProgressDialog` plus the existing messenger.
The prompt shows the resource name and size from the manifest.

# Implementation Notes

- `lib/services/resources/resource_acquisition.dart` defines exceptions,
  `ResourceAcquisitionRequest`, the outcome enum, and the UI typedef.
- `lib/services/resources/resource_service.dart` owns acquisition, dedupe,
  decline cache, and catalog lookup; the locator wires the UI function.
- `lib/ui/common/resource_acquisition_ui.dart` is the injected
  implementation; `lib/main.dart` installs the root navigator key.
- `ResourceUIHelper`, the prompt dialog statics, and
  `onDatabaseMissing` callbacks are removed.
- `GlossService` is removed; callers own gloss acquisition and read through
  `GlossRepository`, which never acquires or prompts.
- Future auto-download settings replace the prompt inside the injected UI;
  background downloads can derive their UI from central download state.

# Alternatives

- **Keep acquisition in each call site.** Preserves the status quo, but
  duplicates dedupe/decline state and blocks settings-driven auto-download.
- **Services receiving `BuildContext` or showing dialogs directly.** Violates
  the layer boundary that services know nothing about widgets.
- **A global acquisition manager view model.** Adds a second owner of resource
  state beside `ResourceService`; the service already answers availability.

# References

- `lib/services/resources/resource_acquisition.dart`
- `lib/services/resources/resource_service.dart`
- `lib/ui/common/resource_acquisition_ui.dart`
- `docs/ARCHITECTURE.md`
