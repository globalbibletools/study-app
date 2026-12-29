import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/rxutils/combine_streams.dart';

void main() {
  group('combineStreams2', () {
    test('waits for both and emits latest values on changes', () async {
      final a = StreamController<int>();
      final b = StreamController<String>();
      final emissions = <String>[];
      final subscription = combineStreams2(
        a.stream,
        b.stream,
        (int a, String b) => '$a:$b',
      ).listen(emissions.add);
      addTearDown(subscription.cancel);

      a.add(1);
      await pumpEventQueue();
      expect(emissions, isEmpty);

      b.add('x');
      await pumpEventQueue();
      expect(emissions, ['1:x']);

      a.add(2);
      await pumpEventQueue();
      expect(emissions, ['1:x', '2:x']);

      b.add('y');
      await pumpEventQueue();
      expect(emissions, ['1:x', '2:x', '2:y']);

      await a.close();
      await b.close();
    });

    test('cancels source subscriptions when cancelled', () async {
      var aCancelled = false;
      var bCancelled = false;
      final a = StreamController<int>(onCancel: () => aCancelled = true);
      final b = StreamController<int>(onCancel: () => bCancelled = true);
      final subscription = combineStreams2(
        a.stream,
        b.stream,
        (int a, int b) => a + b,
      ).listen((_) {});

      await subscription.cancel();
      expect(aCancelled, isTrue);
      expect(bCancelled, isTrue);
    });
  });

  group('combineStreams3', () {
    test('combines three streams and closes when all complete', () async {
      final a = StreamController<int>();
      final b = StreamController<int>();
      final c = StreamController<int>();
      final emissions = <int>[];
      final done = Completer<void>();
      combineStreams3(
        a.stream,
        b.stream,
        c.stream,
        (int a, int b, int c) => a + b + c,
      ).listen(emissions.add, onDone: done.complete);

      a.add(1);
      b.add(2);
      c.add(3);
      await pumpEventQueue();
      expect(emissions, [6]);

      b.add(4);
      await pumpEventQueue();
      expect(emissions, [6, 8]);

      await a.close();
      await b.close();
      await c.close();
      await done.future;
      expect(emissions, [6, 8]);
    });
  });
}
