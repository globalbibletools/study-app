import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/asyncutils/serial_queue.dart';

void main() {
  group('run', () {
    test('runs actions in submission order without overlapping', () async {
      final queue = SerialQueue();
      final releaseFirst = Completer<void>();
      final events = <String>[];

      final first = queue.run(() async {
        events.add('first start');
        await releaseFirst.future;
        events.add('first end');
      });
      final second = queue.run(() async {
        events.add('second');
      });

      await Future<void>.delayed(Duration.zero);
      expect(events, ['first start']);

      releaseFirst.complete();
      await Future.wait([first, second]);

      expect(events, ['first start', 'first end', 'second']);
    });

    test('a failed action does not block later actions', () async {
      final queue = SerialQueue();

      final failed = queue.run<void>(() async {
        throw StateError('boom');
      });
      final after = queue.run(() async => 42);

      await expectLater(failed, throwsStateError);
      expect(await after, 42);
    });

    test('idle waits for work submitted so far', () async {
      final queue = SerialQueue();
      var completed = false;

      queue.run(() async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        completed = true;
      });

      await queue.idle;
      expect(completed, isTrue);
    });
  });

  group('runDeferred', () {
    test('holds the queue until the command is completed', () async {
      final queue = SerialQueue();
      final events = <String>[];

      final first = queue.runDeferred(() async {
        events.add('first');
        return 1;
      });
      final second = queue.run(() async {
        events.add('second');
        return 2;
      });

      expect(await first, 1);
      expect(events, ['first']);

      queue.completeDeferred();
      expect(await second, 2);
      expect(events, ['first', 'second']);
    });

    test('a failed action releases the queue automatically', () async {
      final queue = SerialQueue();

      final failed = queue.runDeferred<int>(() async {
        throw StateError('boom');
      });
      final after = queue.run(() async => 42);

      await expectLater(failed, throwsStateError);
      expect(await after, 42);
    });
  });

  group('runCoalesced', () {
    test('shares one queued task per key', () async {
      final queue = SerialQueue();
      final release = Completer<void>();
      var calls = 0;

      final first = queue.runCoalesced('flush', () async {
        calls++;
        await release.future;
      });
      final second = queue.runCoalesced('flush', () async {
        calls++;
      });

      expect(identical(first, second), isTrue);

      release.complete();
      await Future.wait([first, second]);
      expect(calls, 1);

      await queue.runCoalesced('flush', () async {
        calls++;
      });
      expect(calls, 2);
    });

    test('shares one result per key', () async {
      final queue = SerialQueue();
      final release = Completer<void>();
      var calls = 0;

      Future<bool> command() => queue.runCoalesced('work', () async {
        calls++;
        await release.future;
        return true;
      });

      final first = command();
      final second = command();
      expect(identical(first, second), isTrue);

      release.complete();

      expect(await first, isTrue);
      expect(await second, isTrue);
      expect(calls, 1);
    });

    test('different keys run as separate tasks', () async {
      final queue = SerialQueue();
      final events = <String>[];

      await Future.wait([
        queue.runCoalesced('a', () async {
          events.add('a');
        }),
        queue.runCoalesced('b', () async {
          events.add('b');
        }),
      ]);

      expect(events, ['a', 'b']);
    });

    test(
      'errors complete the shared future and later work continues',
      () async {
        final queue = SerialQueue();

        final coalesced = queue.runCoalesced('flush', () async {
          throw StateError('boom');
        });
        final after = queue.run(() async => 42);

        await expectLater(coalesced, throwsStateError);
        expect(await after, 42);
      },
    );
  });

  group('runUnique', () {
    test('runs one action per key and rejects duplicates', () async {
      final queue = SerialQueue();
      final release = Completer<void>();
      var calls = 0;

      final first = queue.runUnique('work', () async {
        calls++;
        await release.future;
        return 1;
      });
      final duplicate = queue.runUnique('work', () async {
        calls++;
        return 2;
      });

      await expectLater(duplicate, throwsA(isA<InFlightError>()));
      expect(calls, 1);

      release.complete();
      expect(await first, 1);
      expect(calls, 1);
    });

    test('rejects a duplicate while the first is queued', () async {
      final queue = SerialQueue();
      final release = Completer<void>();

      final current = queue.run(() => release.future);
      final first = queue.runUnique('work', () async => 1);
      final duplicate = queue.runUnique('work', () async => 2);

      await expectLater(duplicate, throwsA(isA<InFlightError>()));

      release.complete();
      expect(await first, 1);
      await current;
    });

    test('allows a new action once the previous one settles', () async {
      final queue = SerialQueue();
      var calls = 0;

      Future<int> command() => queue.runUnique('work', () async => ++calls);

      expect(await command(), 1);
      expect(await command(), 2);
    });

    test('a failed action releases the key', () async {
      final queue = SerialQueue();

      await expectLater(
        queue.runUnique<void>('work', () async => throw StateError('boom')),
        throwsStateError,
      );

      expect(await queue.runUnique('work', () async => 42), 42);
    });

    test('different keys do not block each other', () async {
      final queue = SerialQueue();
      final release = Completer<void>();
      final events = <String>[];

      final first = queue.runUnique('a', () async {
        await release.future;
        events.add('a');
      });
      final second = queue.runUnique('b', () async {
        events.add('b');
      });

      release.complete();
      await Future.wait([first, second]);

      expect(events, ['a', 'b']);
    });
  });

  group('close', () {
    test('waits for current work and drops pending work', () async {
      final queue = SerialQueue();
      final release = Completer<void>();
      var currentFinished = false;
      var pendingRan = false;

      final current = queue.run(() async {
        await release.future;
        currentFinished = true;
      });
      final pending = queue.run(() async {
        pendingRan = true;
      });

      final closing = queue.close();
      expect(queue.isClosed, isTrue);

      await expectLater(pending, throwsA(isA<SerialQueueClosed>()));

      release.complete();
      await current;
      await closing;

      expect(currentFinished, isTrue);
      expect(pendingRan, isFalse);
      await expectLater(
        queue.run(() async => pendingRan = true),
        throwsA(isA<SerialQueueClosed>()),
      );
    });

    test('fails pending unique work and rejects new work', () async {
      final queue = SerialQueue();
      final release = Completer<void>();

      final current = queue.run(() => release.future);
      final pending = queue.runUnique('work', () async => 1);
      final pendingExpectation = expectLater(
        pending,
        throwsA(isA<SerialQueueClosed>()),
      );

      final closing = queue.close();
      release.complete();
      await current;
      await closing;
      await pendingExpectation;

      await expectLater(
        queue.runUnique('work', () async => 1),
        throwsA(isA<SerialQueueClosed>()),
      );
    });

    test('drops pending coalesced work', () async {
      final queue = SerialQueue();
      final release = Completer<void>();
      var coalescedRan = false;

      final current = queue.run(() async {
        await release.future;
      });
      final pending = queue.runCoalesced('flush', () async {
        coalescedRan = true;
      });

      final closing = queue.close();
      await expectLater(pending, throwsA(isA<SerialQueueClosed>()));

      release.complete();
      await current;
      await closing;

      expect(coalescedRan, isFalse);
    });

    test(
      'releases the current deferred task before waiting for idle',
      () async {
        final queue = SerialQueue();
        final deferred = queue.runDeferred(() async => 1);

        expect(await deferred, 1);
        await queue.close();

        expect(queue.isClosed, isTrue);
      },
    );

    test('is idempotent', () async {
      final queue = SerialQueue();

      final first = queue.close();
      final second = queue.close();

      expect(identical(first, second), isTrue);
      await first;
      await second;
    });
  });
}
