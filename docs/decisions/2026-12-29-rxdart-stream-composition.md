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

# Implementation Notes

- `AudioPlayerViewModel` combines playback streams with `Rx.combineLatest3`.
- The custom `lib/rxutils/combine_streams.dart` helper is removed.

# Alternatives

- **Keep hand-written `StreamController` helpers.** More code to maintain,
  easy to get cancellation, error forwarding, or latest-wins semantics wrong,
  and duplicates mature library behavior.
- **Adopt a full reactive state library.** Replaces Flutter's notifier model
  and widget integration for a problem stream operators already solve.

# References

- `lib/rxutils/subscription_mixin.dart`
