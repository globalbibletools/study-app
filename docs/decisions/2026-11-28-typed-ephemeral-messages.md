# Typed Ephemeral Messages

- Date: 2026-11-28
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

[App-Level Ephemeral Messages](2026-11-23-ephemeral-messages.md) made
`MessengerViewModel` accept already-localized strings. That works for widgets,
which have a `BuildContext` and can read `AppLocalizations`, but it blocks view
models from emitting messages: a view model must not touch `BuildContext`, and
localizing ahead of the call site would force localization into the service or
view-model layer.

The message content also needs a stable identity independent of its rendered
text. Dispatch-time localization makes duplication depend on wording, so the
same logical event can queue twice if a locale changes or two call sites format
the same event differently. It also makes an already-visible message unable to
re-translate when the user changes locale.

At the same time, many messages originate outside a vertical slice, and the
existing `showInfo(String)` / `showSuccess(String)` / `showWarning(String)` /
`showError(String)` API is used widely. Breaking it would churn unrelated code
for no behavioral benefit.

# Decisions

**Two layers: typed semantic messages and resolvers.** Each vertical slice owns
a vocabulary of messages:

- Layer 1 is a sealed class extending `UserMessage`
  (`lib/ui/messaging/user_message.dart`). It carries typed payload fields and a
  stable `semanticId` following `<slice>.<name>`
  (for example `reading_plan.backup_exported`). Layer 1 files do not import
  `lib/l10n` or any Flutter presentation code, so view models can construct
  and dispatch them.
- Layer 2 is a resolver owned by the same slice. It maps the sealed type
  exhaustively to localized strings using generated `AppLocalizations` getters.
  A resolver is a `MessageResolver`
  (`lib/ui/messaging/message_resolver.dart`), a function that returns `null`
  when the message belongs to another slice.

The messaging slice knows only the `MessageResolver` typedef and `UserMessage`.
It never imports a slice's resolver, so it has no dependency on the app's
message vocabulary.

**Translation is deferred to render time.** `MessengerHost` receives the
assembled resolver list and calls `AppLocalizations.of(context)` while building
the visible card. A locale change mid-display therefore re-renders the message
in the new language, and call sites never need a `BuildContext` just to emit.
A message with no matching resolver is not dropped: it asserts in debug, logs
in release, and falls back to rendering its `semanticId`.

**The composition root assembles resolvers.** `lib/main.dart` imports each
slice's exported resolver and passes the list to `MessengerHost`. This keeps
the messaging slice closed for modification while the app's vocabulary grows:
adding a slice adds one resolver import and one list entry.

**Deduplication uses `(severity, semanticId)`.** Duplicates are logical events,
not identical rendered strings. If a matching `(severity, semanticId)` is
visible, its timer restarts; if it is queued, the queued entry is kept. Payload
differences do not create a second notice. Severity remains part of the key so
the same event at different urgencies is not collapsed.

**The raw-string API remains.** `showInfo(String)` and friends keep their
signatures. Internally each string is wrapped in a `RawTextMessage` whose
`semanticId` is the text itself, preserving the previous text-based
deduplication. `MessengerHost` resolves a `RawTextMessage` directly to its text
before consulting slice resolvers, so resolvers never see raw strings. Typed
entry points use distinct names (`showInfoMessage`, `showSuccessMessage`, and
so on) because Dart has no overloading.

# Implementation Notes

- Core files: `user_message.dart`, `raw_text_message.dart`,
  `message_resolver.dart`, `ephemeral_message.dart`, `messenger_view_model.dart`,
  and `messenger_host.dart` under `lib/ui/messaging/`.
- `EphemeralMessage` wraps a `UserMessage` rather than a rendered string and is
  no longer `@immutable`, since payloads are not guaranteed to be deeply
  immutable. Its `toString` prints the semantic id and severity.
- Each slice keeps its layer 1 vocabulary and layer 2 resolver in separate
  files, for example `lib/reading_plan/ui/reading_plan_messages.dart` and
  `reading_plan_message_resolver.dart`, so the layer 1 import rule is visible
  in the file structure.
- `FakeMessengerViewModel` records `(severity, UserMessage)`. Raw string sends
  surface as `RawTextMessage`; tests resolve expected text with the slice
  resolver and `AppLocalizationsEn`, which needs no `BuildContext`.
- Existing ARB keys are reused; rendered wording is unchanged. Slice message
  classes carry payloads such as paths, file names, or errors instead of
  preformatted strings.

# Alternatives

- **Pass localized strings from view models.** Discarded: view models have no
  `BuildContext`, and injecting a localization service would put localization
  in a layer that should not know about it.
- **Localize at dispatch time from a global locale.** Discarded: the text would
  freeze at the locale in effect when the message was queued, so a locale
  change while a message is visible could not update it.
- **Deduplicate on rendered text.** Discarded: it couples identity to wording,
  breaks when a message is rendered in another locale, and treats different
  formatting of one event as different events.
- **A single global enum of message ids.** Discarded: it puts every slice's
  vocabulary in a central file, contradicting slice ownership and forcing
  changes to shared code whenever a slice adds a message.
- **Require view models to resolve their own text.** Discarded: it reintroduces
  the `BuildContext` problem and defeats the deferred-translation goal.
- **Drop unknown messages silently.** Discarded: a missing resolver is a
  programming error, and silently hiding a user-visible notice hides the bug.
  Falling back to the semantic id keeps the event visible and diagnosable.

# References

- [App-Level Ephemeral Messages](2026-11-23-ephemeral-messages.md)
- [Vertical Slices](2026-11-19-vertical-slices.md)
- [Four-Layer Architecture](2026-11-18-four-layer-architecture.md)
- `docs/ARCHITECTURE.md` — view models never receive `BuildContext`
