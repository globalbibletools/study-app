import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/rxutils/combine_streams.dart';

void main() {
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
