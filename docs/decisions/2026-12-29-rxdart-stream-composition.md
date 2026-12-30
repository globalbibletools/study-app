# rxDart Stream Composition

- Date: 2026-12-29
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

Composing reactive streams across the app led to hand-rolled stream
controllers and combiner helpers. That logic obscured the actual state
transitions and duplicated operators already provided by `rxdart`, which is
already in the dependency graph.

# Decisions

1. **Use `rxdart` for stream composition.** Use operators such as
   `Rx.combineLatest*`, `distinct`, and `switchMap` instead of maintaining
   custom stream helpers under `lib/rxutils/`. `rxdart` is a direct dependency.
2. **Switch dynamic streams with `switchMap`.** When a view model must replace
   one stream for another, use `switchMap` over a stream of requests rather
   than manually tracking and replacing per-stream subscriptions.
3. **Serialize stream-driven state changes.** Stream callbacks that mutate view
   model state run through the view model's serialized command queue
   (`SerializedCommandsMixin` or a `SerialQueue`); `deriveStream` queues later
   callbacks itself, unless the operation is explicitly latest-wins and
   cancelled-and-replaced.
4. **Initial stream values go to initialization functions.** `deriveStream`
   awaits the first value or error in the initialization task and queues later
   events; see [View Model
   Subscriptions](2026-12-28-view-model-subscriptions.md) for error and
   disposal semantics.

# Implementation Notes

- `AudioQueryService.watchChapter` uses `switchMap` for latest-wins chapter loads
  and `AudioPlayerViewModel` uses `switchMap` to switch the active chapter
  watch, in addition to `Rx.combineLatest3` for playback streams.
- The custom `lib/rxutils/combine_streams.dart` helper is removed.
- View models use `deriveStream` with their `SerialQueue` for state streams
  whose initial value or error must be awaited during initialization.

# Alternatives

- **Keep hand-written `StreamController` helpers.** More code to maintain,
  easy to get cancellation, error forwarding, or latest-wins semantics wrong,
  and duplicates mature library behavior.
- **Adopt a full reactive state library.** Replaces Flutter's notifier model
  and widget integration for a problem stream operators already solve.

# References

- [View Model Subscriptions](2026-12-28-view-model-subscriptions.md)
- [Audio Query Service](2026-12-29-audio-query-service.md)
- `lib/rxutils/subscription_mixin.dart`
