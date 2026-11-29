# User Messages via Semantic Exceptions

- Date: 2026-11-28
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

[App-Level Ephemeral Messages](2026-11-23-ephemeral-messages.md) made
`MessengerViewModel` accept already-localized strings. That works for widgets,
which have a `BuildContext` and can read `AppLocalizations`, but it leaves view
models and services with no way to send a message: they must not touch
`BuildContext`, and localizing below the widget layer would put l10n in the
wrong layer.

An earlier attempt, [PR #213](https://github.com/globalbibletools/study-app/pull/213)
("Dispatch typed, localization-free ephemeral messages"), replaced string
content with a two-layer typed pipeline: each slice owned a sealed
`UserMessage` vocabulary, a per-slice resolver mapped it to localized text, and
a composition root fed the resolvers to `MessengerHost`. That approach was
built, evaluated, and rejected. This record documents the chosen alternative
and why the pipeline is not the model to keep.

# Decisions

**Failures surface as typed, semantic exceptions.** Each vertical slice owns a
sealed exception vocabulary, such as a `DownloadException` family with
`DownloadFailed`. A service or view model throws the member that names the
semantics at the site that knows them. The exception is the error channel;
there is no parallel message type.

**Widgets localize at the catch site.** A widget catches the exception where
`AppLocalizations` is in scope, logs the underlying cause, maps the exception
to a localized string inline, and sends that string through the existing
`MessengerViewModel` API:

```dart
try {
  await download();
} on DownloadFailed catch (e, stackTrace) {
  error('Download failed', error: e, stackTrace: stackTrace);
  messenger.showError(l10n.downloadFailed);
}
```

`MessengerViewModel` keeps its string-only API. There is no resolver
machinery, no typed message pipeline, and no message contract shared across
slices.

**Success and info messages are command results.** Confirmation such as "backup
exported" or "verse copied" is not an error. After awaiting a command, the
widget sends the localized string inline, with no exception involved.

**Unanticipated exceptions stay loud.** They either fall through to a generic
catch (`l10n.errorMessage`) or bubble to the app's error handler. They are not
silently converted into a payload-less message.

# Implementation Notes

- **Why the typed pipeline was rejected.** Every actual dispatch site today is
  a widget with l10n in scope, so `UserMessage`, the per-slice resolvers, the
  composition root, and `RawTextMessage` served no current caller. The
  pipeline also double-encodes errors: services already throw, and the widget
  converts the throw into a second, parallel message vocabulary. That
  conversion invites swallowing, because it can discard the cause
  (`catch (_) { showErrorMessage(const ChangelogLoadFailed()); }`). Exceptions
  already carry the cause to the catch site, where it can be logged and mapped
  in one place.
- **Convention: catch and notify exactly once.** Never rethrow past the site
  that toasted. A caller above it would either duplicate the notice or mistake
  a handled failure for an unhandled one.
- **Expected outcomes are not exceptions.** Validation failures, empty-state
  warnings, and similar normal results stay domain results. Widgets read the
  result and send the string; do not throw for an outcome the domain already
  models.
- **Deduplication remains text-based.** `MessengerViewModel` still coalesces on
  `(severity, text)`, so identity is locale-dependent. This is accepted for
  now; a stable identity would require a typed payload after all.
- **Typed exceptions are a service contract.** They become part of the public
  surface a caller must handle, which amends
  [ARCHITECTURE.md](../ARCHITECTURE.md)'s statement that services communicate
  only through return values and streams.
- **Background errors are not solved here.** Download failures mid-queue and
  audio errors have no widget `await` site. When those must surface, a
  zone-guarded error sink feeding `MessengerHost` will be needed. That is
  deliberate future work, not part of this decision; today such errors are
  logged rather than toasted.
- **Salvage from PR #213.** Its message vocabularies translate almost 1:1 into
  the sealed exception vocabularies: reuse the names and payloads, and place
  each family where its slice placed the message. Its per-slice resolver switch
  tables are the reference for which `l10n` getter each catch site should use.

# Alternatives

- **The typed, localization-free message pipeline from PR #213.** Rejected:
  no current caller needs it, it double-encodes errors already carried by
  exceptions, and converting a throw to a semantic message without a payload
  discards the cause.
- **Localize in view models or services.** Rejected: both lack a
  `BuildContext`, and injecting localization below the widget layer puts l10n
  where the architecture forbids it.
- **Keep strings and let view models build them from a global locale.**
  Rejected: the text freezes at the locale in effect when the message is
  queued, and it moves formatting into the wrong layer.
- **Swallow errors and show a generic message everywhere.** Rejected: it hides
  the cause the catch site already has and makes failures undiagnosable.

# References

- [App-Level Ephemeral Messages](2026-11-23-ephemeral-messages.md)
- [Vertical Slices](2026-11-19-vertical-slices.md)
- [Four-Layer Architecture](2026-11-18-four-layer-architecture.md)
- [PR #213 — Dispatch typed, localization-free ephemeral messages](https://github.com/globalbibletools/study-app/pull/213)
- `docs/ARCHITECTURE.md` — service communication and widget responsibilities
