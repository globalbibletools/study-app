# Serialized Commands Mixin

- Date: 2026-12-28
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

View models that serialize async commands with `SerialQueue` previously
repeated the same plumbing: a private queue, wrappers around the queue API, a
local `_setState` guard, and an asynchronous `dispose` that closed the queue
and then registered teardown work. That pattern had two problems:

- Tasks checked a disposed flag and skipped their final state update, even
  though skipping cleanup can leave persisted state and view state out of sync.
- Teardown was not split by when it is safe to run. Inputs that create new
  stimuli can be torn down immediately, but state a running command may touch
  must survive until that command has drained.

# Decisions

1. **Use `SerializedCommandsMixin` on `ChangeNotifier`.** It lives in
   `lib/asyncutils/serialized_commands_mixin.dart` and owns one private
   `SerialQueue`. It exposes protected wrappers matching the queue API
   (`run`, `runCoalesced`, `runUnique`, `runDeferred`, `completeDeferred`),
   the `commandQueue` getter, and a protected
   `setState(VoidCallback fn, {bool notify = true})`.

2. **Disposal is a two-phase synchronous-start contract.** `dispose()` is
   synchronous and idempotent. It marks disposal started, closes the queue
   synchronously (pending tasks complete with `SerialQueueClosed`, new
   submissions are rejected, the current task continues), runs
   `disposeInputs()` immediately, then awaits queue close. After the current
   task ends, it sets the final torn-down flag, runs `disposeResources()`
   synchronously, and calls `super.dispose()`. `disposeAsync()` returns the
   same future for tests and owners that need to await completion.

3. **Tasks assume a live view model.** Tasks do not check disposal state. The
   current in-flight task keeps running through the drain and may mutate state
   and notify through `setState`. `setState` is blocked only after final
   teardown; pending tasks never run.

4. **Split teardown by what a running task may touch.** `disposeInputs()`
   tears down stimulus sources only: timers, subscriptions, observers, and
   external listeners that create new work. `disposeResources()` tears down
   state and resources the in-flight task may touch: `ValueNotifier`s,
   `StreamController`s, child view models, and the like.

5. **Release deferred tasks on close.** `SerialQueue.close()` releases the
   current deferred task before awaiting idle so disposal cannot hang on
   `runDeferred`.

6. **`ReadingPlanDetailViewModel` is the first adopter.** It drops its private
   queue, `_disposed`, local `_setState`, and custom `dispose()`, and uses the
   mixin helpers. Other view models migrate in follow-up tasks.

# Implementation Notes

- `super.dispose()` must run once after drain. Wrap `disposeResources()` in
  `try/finally` so `super.dispose()` still runs if a teardown hook throws.
- Keep unhandled `SerialQueueClosed` errors from fire-and-forget raw commands
  out of scope for now; `deriveStream` handles the disposal race for stream
  callbacks.
- `dispose()` remains `void` to match `ChangeNotifier`; `disposeAsync()` is the
  awaitable path. Repeated `dispose()`/`disposeAsync()` calls share one
  disposal.
- Update relevant test teardown to await `disposeAsync()` where deterministic
  cleanup is needed.

# Alternatives

- **Keep per-view-model queue and disposal boilerplate.** Repeats the same
  guard logic in every view model and makes the input/resource teardown split
  easy to get wrong.
- **Make `dispose()` asynchronous.** `ChangeNotifier.dispose` is synchronous
  and widget disposal cannot await it.
- **Keep tasks checking disposed state.** Tasks would skip final state updates
  and notifications during drain, leaving view state stale relative to
  completed work.

# References

- `lib/asyncutils/serialized_commands_mixin.dart`
- `lib/asyncutils/serial_queue.dart`
- `docs/ARCHITECTURE.md` — Asynchrony in view models
- [Serialized View Model Commands](2026-11-25-serialized-view-model-commands.md)
