# View Model Subscriptions

- Date: 2026-12-28
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

View models subscribe to repository streams and listenables and must cancel
every subscription when they are disposed. Each view model was repeating the
tracking, disposal, initial-load awaiting, and error-logging boilerplate, and
default stream error logs pointed at the subscription closure instead of the
view model that subscribed.

The shared pattern cannot depend on `ChangeNotifier`: some view models use
async disposal, and some subscription owners are not notifiers.

# Decisions

1. **Use `SubscriptionMixin`** in `lib/rxutils/subscription_mixin.dart`. It is
   unconstrained, does not override `dispose()`, and exposes
   `deriveStream`, `subscribeStream`, `subscribeListenable`, and
   `disposeSubscriptions`. Owners call `disposeSubscriptions()` from their own
   disposal path, before closing their async queue.
2. **`deriveStream` awaits the first event.** It calls `onData` before
   completing the future. Stream errors go through `onError`, or a default
   handler that logs with caller context and rethrows the original error and
   stack trace. For an initial error, returning from the handler completes the
   future and throwing fails it with the thrown error, without cancelling the
   subscription. Later events and errors continue normally. Closing before an
   event fails the future with a `StateError`, and disposal fails a pending
   future with `SubscriptionDisposed`. A callback exception still completes
   the pending future before propagating.
3. **`subscribeStream` attaches immediately without awaiting state.**
   It does not synthesize an initial event and routes every error, including
   the first, to `onError` or the default logger. `subscribeListenable` works
   with any `Listenable` and only runs on later changes.
4. **Default stream errors `log.error` with subscription-time caller context
   and rethrow.** `Caller.current()` accepts optional `skip` and `ignorePaths`
   arguments; the mixin ignores its own frames so logs record the view model
   call site's filename and scope while keeping the stream error's stack
   trace.
5. **Disposal is synchronous, idempotent, and safe in any order.** It cancels
   tracked streams, removes tracked listeners, clears tracking, and fails
   pending derivations. Subscribing after disposal is a no-op. The mixin never
   disposes notifiers owned by the view model.

# Implementation Notes

- Callback exceptions from stream `onData` are not caught or routed to
  `onError`; normal Dart stream behavior applies. Async work belongs in the
  view model's `SerialQueue` with stale/disposed guards.
- Existing view models are not migrated in the task that introduced the mixin.
- `Caller.current()` remains backward compatible for logger callers; its
  default skips `services/logging/`.

# Alternatives

- **A `ChangeNotifier` mixin with a `dispose()` override.** Convenient for
  notifier view models, but unusable by asynchronous-disposal owners and
  forces a superclass/mixin coupling.
- **Per-view-model subscription helpers.** Duplicates cancellation, pending
  load failure, and caller-context logging in every view model.

# References

- `lib/rxutils/subscription_mixin.dart`
- `lib/services/logging/caller.dart`
- `docs/decisions/2026-11-25-serialized-view-model-commands.md`
- `docs/ARCHITECTURE.md`
