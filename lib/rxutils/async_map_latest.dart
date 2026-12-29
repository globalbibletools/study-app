import 'dart:async';

Stream<R> asyncMapLatest<T, R>(
  Stream<T> stream,
  Future<R> Function(T value) transform,
) {
  late StreamController<R> controller;
  StreamSubscription<T>? subscription;
  var generation = 0;
  var latestPending = false;
  var sourceDone = false;
  var closed = false;

  void closeIfDone() {
    if (sourceDone && !latestPending && !controller.isClosed) {
      controller.close();
    }
  }

  Future<void> run(T value) async {
    final current = ++generation;
    latestPending = true;
    try {
      final result = await transform(value);
      if (closed || current != generation) return;
      if (!controller.isClosed) controller.add(result);
    } catch (error, stackTrace) {
      if (closed || current != generation) return;
      if (!controller.isClosed) controller.addError(error, stackTrace);
    } finally {
      if (current == generation) {
        latestPending = false;
        closeIfDone();
      }
    }
  }

  controller = StreamController<R>(
    onListen: () {
      subscription = stream.listen(
        (value) {
          unawaited(run(value));
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!closed && !controller.isClosed) {
            controller.addError(error, stackTrace);
          }
        },
        onDone: () {
          sourceDone = true;
          closeIfDone();
        },
      );
    },
    onCancel: () async {
      closed = true;
      generation++;
      final active = subscription;
      subscription = null;
      await active?.cancel();
    },
  );

  return controller.stream;
}
