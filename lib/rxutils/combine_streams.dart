import 'dart:async';

Stream<R> combineStreams2<A, B, R>(
  Stream<A> a,
  Stream<B> b,
  R Function(A a, B b) combine,
) {
  return _combineLatest([
    a,
    b,
  ], (values) => combine(values[0] as A, values[1] as B));
}

Stream<R> combineStreams3<A, B, C, R>(
  Stream<A> a,
  Stream<B> b,
  Stream<C> c,
  R Function(A a, B b, C c) combine,
) {
  return _combineLatest([
    a,
    b,
    c,
  ], (values) => combine(values[0] as A, values[1] as B, values[2] as C));
}

Stream<R> _combineLatest<T, R>(
  List<Stream<T>> streams,
  R Function(List<T> values) combine,
) {
  late StreamController<R> controller;
  final subscriptions = <StreamSubscription<T>>[];
  final latest = List<T?>.filled(streams.length, null);
  final hasValue = List<bool>.filled(streams.length, false);
  var closed = false;
  var completed = 0;

  Future<void> cancelAll() async {
    final active = List<StreamSubscription<T>>.of(subscriptions);
    subscriptions.clear();
    for (final subscription in active) {
      await subscription.cancel();
    }
  }

  void emit() {
    if (closed || controller.isClosed || hasValue.contains(false)) return;
    controller.add(combine(latest.cast<T>()));
  }

  void onStreamDone() {
    completed++;
    if (completed != streams.length || closed) return;
    closed = true;
    unawaited(
      cancelAll().whenComplete(() {
        if (!controller.isClosed) controller.close();
      }),
    );
  }

  controller = StreamController<R>(
    onListen: () {
      for (var i = 0; i < streams.length; i++) {
        final index = i;
        subscriptions.add(
          streams[index].listen(
            (value) {
              latest[index] = value;
              hasValue[index] = true;
              emit();
            },
            onError: (Object error, StackTrace stackTrace) {
              if (!closed && !controller.isClosed) {
                controller.addError(error, stackTrace);
              }
            },
            onDone: onStreamDone,
          ),
        );
      }
    },
    onCancel: () async {
      closed = true;
      await cancelAll();
    },
  );

  return controller.stream;
}
