import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/rxutils/subscription_mixin.dart';
import 'package:gbt/services/logging/app_logger.dart';
import 'package:gbt/services/logging/log_statement.dart';
import 'package:gbt/services/service_locator.dart';

import '../fixtures/recording_log_writer.dart';

class _Subject with SubscriptionMixin {}

class _TestChangeNotifier extends ChangeNotifier {
  void emit() => notifyListeners();
}

class _ManualListenable implements Listenable {
  final List<VoidCallback> _listeners = [];

  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  void emit() {
    for (final listener in _listeners.toList()) {
      listener();
    }
  }
}

void main() {
  group('deriveStream', () {
    test('awaits the first handler and queues later handlers', () async {
      final subject = _Subject();
      final queue = SerialQueue();
      final controller = StreamController<int>();
      final events = <String>[];
      final release = Completer<void>();

      final initialized = queue.run(() async {
        events.add('init start');
        await subject.deriveStream(
          controller.stream,
          onData: (value) async {
            events.add('data $value start');
            if (value == 1) await release.future;
            events.add('data $value end');
          },
          onError: (_, _) => events.add('error'),
          queue: queue,
        );
        events.add('init end');
      });

      controller.add(1);
      await pumpEventQueue();
      expect(events, ['init start', 'data 1 start']);

      controller.add(2);
      controller.add(3);
      await pumpEventQueue();
      expect(events, ['init start', 'data 1 start']);

      release.complete();
      await initialized;
      await queue.idle;
      expect(events, [
        'init start',
        'data 1 start',
        'data 1 end',
        'init end',
        'data 2 start',
        'data 2 end',
        'data 3 start',
        'data 3 end',
      ]);
      await controller.close();
    });

    test('awaits a graceful initial error and queues later events', () async {
      final subject = _Subject();
      final queue = SerialQueue();
      final controller = StreamController<int>();
      final events = <String>[];

      final initialized = queue.run(() async {
        await subject.deriveStream(
          controller.stream,
          onData: (value) => events.add('data $value'),
          onError: (error, _) => events.add('error $error'),
          queue: queue,
        );
        events.add('init end');
      });

      controller.addError(StateError('first'));
      await initialized;
      expect(events, ['error Bad state: first', 'init end']);
      expect(controller.hasListener, isTrue);

      controller.add(42);
      controller.addError(StateError('later'));
      await pumpEventQueue();
      await queue.idle;
      expect(events, [
        'error Bad state: first',
        'init end',
        'data 42',
        'error Bad state: later',
      ]);
      await controller.close();
    });

    test('fails and cancels subscription when first handler throws', () async {
      final subject = _Subject();
      final queue = SerialQueue();
      final controller = StreamController<int>();

      final initialized = queue.run(
        () => subject.deriveStream(
          controller.stream,
          onData: (_) => throw StateError('fatal'),
          onError: (_, _) {},
          queue: queue,
        ),
      );

      controller.add(1);
      await expectLater(initialized, throwsStateError);
      expect(controller.hasListener, isFalse);
      await controller.close();
    });

    test(
      'fails and cancels subscription when first error handler throws',
      () async {
        final subject = _Subject();
        final queue = SerialQueue();
        final controller = StreamController<int>();

        final initialized = queue.run(
          () => subject.deriveStream(
            controller.stream,
            onData: (_) {},
            onError: (_, _) => throw StateError('fatal'),
            queue: queue,
          ),
        );

        controller.addError(StateError('initial'));
        await expectLater(initialized, throwsStateError);
        expect(controller.hasListener, isFalse);
        await controller.close();
      },
    );

    test('surfaces later handler errors as uncaught errors', () async {
      final subject = _Subject();
      final queue = SerialQueue();
      final controller = StreamController<int>();
      final zoneErrors = <Object>[];

      await runZonedGuarded<Future<void>>(() async {
        final initialized = queue.run(
          () => subject.deriveStream(
            controller.stream,
            onData: (value) {
              if (value > 1) throw StateError('later');
            },
            onError: (_, _) {},
            queue: queue,
          ),
        );
        controller.add(1);
        await initialized;
        controller.add(2);
        await pumpEventQueue();
        await queue.idle;
        await controller.close();
      }, (error, _) => zoneErrors.add(error));

      expect(zoneErrors.single, isA<StateError>());
    });

    test('ignores later events after the queue closes', () async {
      final subject = _Subject();
      final queue = SerialQueue();
      final controller = StreamController<int>();
      final values = <int>[];

      final initialized = queue.run(
        () => subject.deriveStream(
          controller.stream,
          onData: values.add,
          onError: (_, _) {},
          queue: queue,
        ),
      );
      controller.add(1);
      await initialized;
      await queue.close();

      controller.add(2);
      await pumpEventQueue();
      await pumpEventQueue();
      expect(values, [1]);
      await controller.close();
    });

    test('fails when the stream closes before the first event', () async {
      final subject = _Subject();
      final queue = SerialQueue();
      final controller = StreamController<int>();

      final initialized = queue.run(
        () => subject.deriveStream(
          controller.stream,
          onData: (_) {},
          onError: (_, _) {},
          queue: queue,
        ),
      );

      await controller.close();
      await expectLater(initialized, throwsStateError);
    });

    test(
      'disposal fails a pending initial and cancels the subscription',
      () async {
        final subject = _Subject();
        final queue = SerialQueue();
        final controller = StreamController<int>();

        final initialized = queue.run(
          () => subject.deriveStream(
            controller.stream,
            onData: (_) {},
            onError: (_, _) {},
            queue: queue,
          ),
        );
        await pumpEventQueue();
        final expectation = expectLater(
          initialized,
          throwsA(isA<SubscriptionDisposed>()),
        );

        subject.disposeSubscriptions();
        await expectation;
        await pumpEventQueue();
        expect(controller.hasListener, isFalse);
        await controller.close();
      },
    );

    test('fails after disposal without subscribing', () async {
      final subject = _Subject();
      final queue = SerialQueue();
      final controller = StreamController<int>();
      subject.disposeSubscriptions();

      final future = queue.run(
        () => subject.deriveStream(
          controller.stream,
          onData: (_) {},
          onError: (_, _) {},
          queue: queue,
        ),
      );
      expect(controller.hasListener, isFalse);
      await expectLater(future, throwsA(isA<SubscriptionDisposed>()));
      unawaited(controller.close());
    });
  });

  group('subscribeStream', () {
    test('attaches immediately and routes all errors to onError', () async {
      final subject = _Subject();
      final controller = StreamController<int>();
      final values = <int>[];
      final errors = <Object>[];

      subject.subscribeStream(
        controller.stream,
        values.add,
        onError: (error, _) => errors.add(error),
      );
      expect(controller.hasListener, isTrue);
      expect(values, isEmpty);

      final firstError = StateError('first');
      controller.addError(firstError);
      await pumpEventQueue();
      expect(errors, [same(firstError)]);

      controller.add(1);
      await pumpEventQueue();
      expect(values, [1]);

      final secondError = StateError('second');
      controller.addError(secondError);
      await pumpEventQueue();
      expect(errors, [same(firstError), same(secondError)]);

      subject.disposeSubscriptions();
      await pumpEventQueue();
      expect(controller.hasListener, isFalse);

      controller.add(2);
      await pumpEventQueue();
      expect(values, [1]);

      await controller.close();
    });

    test('returns a subscription that can be cancelled individually', () async {
      final subject = _Subject();
      final controller = StreamController<int>();
      final values = <int>[];

      final subscription = subject.subscribeStream(
        controller.stream,
        values.add,
      );
      expect(subscription, isNotNull);
      expect(controller.hasListener, isTrue);

      subject.cancelSubscription(subscription!);
      await pumpEventQueue();
      expect(controller.hasListener, isFalse);

      controller.add(1);
      await pumpEventQueue();
      expect(values, isEmpty);
      await controller.close();
    });

    test('does not subscribe after disposal', () async {
      final subject = _Subject();
      subject.disposeSubscriptions();
      final controller = StreamController<int>();
      var calls = 0;

      subject.subscribeStream(controller.stream, (_) => calls++);
      expect(controller.hasListener, isFalse);

      controller.add(1);
      await pumpEventQueue();
      expect(calls, 0);
    });
  });

  group('subscribeListenable', () {
    test('supports ChangeNotifier and ValueNotifier after changes', () {
      final subject = _Subject();
      final changeNotifier = _TestChangeNotifier();
      final valueNotifier = ValueNotifier<int>(0);
      var changeCalls = 0;
      var valueCalls = 0;

      subject.subscribeListenable(changeNotifier, () => changeCalls++);
      subject.subscribeListenable(valueNotifier, () => valueCalls++);

      expect(changeCalls, 0);
      expect(valueCalls, 0);

      changeNotifier.emit();
      valueNotifier.value = 1;
      expect(changeCalls, 1);
      expect(valueCalls, 1);

      subject.disposeSubscriptions();

      changeNotifier.emit();
      valueNotifier.value = 2;
      expect(changeCalls, 1);
      expect(valueCalls, 1);
    });

    test('does not invoke immediately and propagates callback exceptions', () {
      final subject = _Subject();
      final listenable = _ManualListenable();
      var calls = 0;

      subject.subscribeListenable(listenable, () {
        calls++;
        throw StateError('listener');
      });
      expect(calls, 0);
      expect(listenable.emit, throwsStateError);
      expect(calls, 1);

      subject.disposeSubscriptions();
      listenable.emit();
      expect(calls, 1);
    });

    test('does not subscribe after disposal', () {
      final subject = _Subject();
      subject.disposeSubscriptions();
      final notifier = ValueNotifier<int>(0);
      var calls = 0;

      subject.subscribeListenable(notifier, () => calls++);
      notifier.value = 1;
      expect(calls, 0);
    });
  });

  group('disposeSubscriptions', () {
    test('is idempotent and disposes streams and listeners together', () async {
      final subject = _Subject();
      final controller = StreamController<int>();
      final notifier = ValueNotifier<int>(0);
      var streamCalls = 0;
      var listenerCalls = 0;

      subject.subscribeStream(controller.stream, (_) => streamCalls++);
      subject.subscribeListenable(notifier, () => listenerCalls++);
      subject.disposeSubscriptions();
      subject.disposeSubscriptions();

      await pumpEventQueue();
      expect(controller.hasListener, isFalse);

      controller.add(1);
      notifier.value = 1;
      await pumpEventQueue();
      expect(streamCalls, 0);
      expect(listenerCalls, 0);
      await controller.close();
    });

    test('does not dispose notifiers owned by the view model', () {
      final subject = _Subject();
      final notifier = ValueNotifier<int>(0);
      var notified = false;
      notifier.addListener(() => notified = true);

      subject.disposeSubscriptions();
      notifier.value = 1;
      expect(notified, isTrue);
    });
  });

  group('default stream error logging', () {
    late RecordingLogWriter writer;

    setUp(() async {
      await getIt.reset();
      writer = RecordingLogWriter();
      getIt.registerSingleton<AppLogger>(
        AppLogger(clock: () => DateTime.utc(2026, 1, 1), writers: [writer]),
      );
    });

    tearDown(() async {
      await getIt.reset();
    });

    test(
      'logs deriveStream errors with call site context without rethrowing',
      () async {
        final subject = _Subject();
        final queue = SerialQueue();
        final controller = StreamController<int>();
        final stack = StackTrace.fromString('#0 derive error stack');

        final initialized = _deriveWithDefaultLogging(
          subject,
          queue,
          controller.stream,
        );
        controller.addError(StateError('boom'), stack);
        await initialized;

        expect(writer.statements, hasLength(1));
        final statement = writer.statements.single;
        _expectCallerContext(statement, scope: '_deriveWithDefaultLogging');
        expect(statement.level, LogLevel.error);
        expect(statement.error, contains('Bad state: boom'));
        expect(statement.stackTrace, stack.toString());

        final laterStack = StackTrace.fromString('#0 later derive error stack');
        controller.addError(StateError('later'), laterStack);
        await pumpEventQueue();
        await queue.idle;

        expect(writer.statements, hasLength(2));
        final laterStatement = writer.statements.last;
        _expectCallerContext(
          laterStatement,
          scope: '_deriveWithDefaultLogging',
        );
        expect(laterStatement.error, contains('Bad state: later'));
        expect(laterStatement.stackTrace, laterStack.toString());
        await controller.close();
      },
    );

    test(
      'logs and rethrows subscribeStream errors with call site context',
      () async {
        final subject = _Subject();
        final error = StateError('boom');
        final stack = StackTrace.fromString('#0 subscribe error stack');
        final zoneErrors = <Object>[];

        await runZonedGuarded<Future<void>>(() async {
          final controller = StreamController<int>();
          _subscribeWithDefaultLogging(subject, controller.stream);
          controller.addError(error, stack);
          await pumpEventQueue();
          await controller.close();
        }, (error, _) => zoneErrors.add(error));

        expect(zoneErrors, [same(error)]);
        expect(writer.statements, hasLength(1));
        final statement = writer.statements.single;
        _expectCallerContext(statement, scope: '_subscribeWithDefaultLogging');
        expect(statement.level, LogLevel.error);
        expect(statement.error, contains('Bad state: boom'));
        expect(statement.stackTrace, stack.toString());
      },
    );
  });
}

Future<void> _deriveWithDefaultLogging(
  SubscriptionMixin subject,
  SerialQueue queue,
  Stream<int> stream,
) {
  return queue.run(
    () => subject.deriveStream(stream, onData: (_) {}, queue: queue),
  );
}

void _subscribeWithDefaultLogging(
  SubscriptionMixin subject,
  Stream<int> stream,
) {
  subject.subscribeStream(stream, (_) {});
}

void _expectCallerContext(LogStatement statement, {required String scope}) {
  expect(statement.filename, 'subscription_mixin_test.dart');
  expect(statement.scope, contains(scope));
  expect(statement.scope, isNot(contains('subscription_mixin.dart')));
}
