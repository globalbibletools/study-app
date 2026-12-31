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
   unconstrained, does not override `dispose()`, and exposes `deriveStream`,
   `subscribeStream`, `subscribeListenable`, and `disposeSubscriptions`. Owners
   call `disposeSubscriptions()` from their own disposal path, before closing
   their async queue.
2. **Use `deriveStream` for state streams.** It takes the view model's
   `SerialQueue` and one data handler plus an error callback. It subscribes
   immediately and awaits the first input in the caller's queued task: the
   first value or error runs its handler directly, so that handler finishes
   before initialization proceeds. Later values and errors are submitted as
   separate queued tasks. A graceful initial error handler that returns lets
   initialization continue with its fallback state; one that throws fails the
   waiting future and cancels the subscription. When no error handler is
   provided, `deriveStream` logs the error with the call site's filename and
   scope and treats it as handled. Later handler errors surface as uncaught
   errors, and `SerialQueueClosed` is ignored internally so disposal races do
   not surface. Closing before the first event fails the future with a
   `StateError`, and disposal fails a pending first event with
   `SubscriptionDisposed`.
3. **`subscribeStream` attaches immediately without awaiting state.**
   It does not synthesize an initial event and routes every error, including
   the first, to `onError` or the default logger. `subscribeListenable` works
   with any `Listenable` and only runs on later changes.
4. **Default stream errors `log.error` with subscription-time caller context.**
   `Caller.current()` accepts optional `skip` and `ignorePaths` arguments; the
   mixin ignores its own frames so logs record the view model call site's
   filename and scope while keeping the stream error's stack trace.
   `subscribeStream` rethrows after logging; `deriveStream` treats the error as
   handled so initialization can continue with its fallback state.
5. **Disposal is synchronous, idempotent, and safe in any order.** It cancels
   tracked streams, removes tracked listeners, clears tracking, and fails
   pending initial events. Subscribing after disposal is a no-op. The mixin
   never disposes notifiers owned by the view model.

# Implementation Notes

- Call `deriveStream` from inside a queued task (the initialization `run`)
  so its first handler and error callback run in that task's scope. Calling it
  outside a queued task runs the first handler unserialized.
- Callback exceptions from `subscribeStream` are not caught or routed to
  `onError`; normal Dart stream behavior applies. State streams that need
  initialization handling use `deriveStream`; event streams stay on
  `subscribeStream`.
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
