import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/rxutils/async_map_latest.dart';

void main() {
  test('latest-wins ignores an earlier transform that resolves late', () async {
    final source = StreamController<int>();
    final firstGate = Completer<String>();
    final secondGate = Completer<String>();
    final emissions = <String>[];
    final subscription = asyncMapLatest<int, String>(source.stream, (value) {
      return value == 1 ? firstGate.future : secondGate.future;
    }).listen(emissions.add);
    addTearDown(subscription.cancel);

    source.add(1);
    await pumpEventQueue();
    source.add(2);
    await pumpEventQueue();

    secondGate.complete('second');
    await pumpEventQueue();
    expect(emissions, ['second']);

    firstGate.complete('first');
    await pumpEventQueue();
    expect(emissions, ['second']);

    await source.close();
  });

  test('ignores stale work after unsubscribe', () async {
    final source = StreamController<int>();
    final gate = Completer<String>();
    final emissions = <String>[];
    final subscription = asyncMapLatest<int, String>(
      source.stream,
      (_) => gate.future,
    ).listen(emissions.add);

    source.add(1);
    await pumpEventQueue();
    await subscription.cancel();
    gate.complete('value');
    await pumpEventQueue();
    expect(emissions, isEmpty);
  });

  test(
    'forwards source errors and waits for the latest transform on close',
    () async {
      final source = StreamController<int>();
      final gate = Completer<String>();
      final emissions = <String>[];
      final errors = <Object>[];
      final done = Completer<void>();
      asyncMapLatest<int, String>(source.stream, (_) => gate.future).listen(
        emissions.add,
        onError: (Object error) => errors.add(error),
        onDone: done.complete,
      );

      source.add(1);
      await pumpEventQueue();
      final error = StateError('source');
      source.addError(error);
      await pumpEventQueue();
      expect(errors, [same(error)]);

      await source.close();
      await pumpEventQueue();
      expect(done.isCompleted, isFalse);

      gate.complete('done');
      await done.future;
      expect(emissions, ['done']);
    },
  );
}
