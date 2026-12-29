import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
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
    test(
      'awaits the initial event and calls onData before completing',
      () async {
        final subject = _Subject();
        final controller = StreamController<int>();
        final events = <String>[];
        var futureCompleted = false;

        final future = subject.deriveStream(controller.stream, (value) {
          expect(futureCompleted, isFalse);
          events.add('data:$value');
        });
        unawaited(future.then((_) => futureCompleted = true));

        await pumpEventQueue();
        expect(events, isEmpty);
        expect(futureCompleted, isFalse);

        controller.add(1);
        await future;
        expect(events, ['data:1']);
        expect(futureCompleted, isTrue);

        await controller.close();
      },
    );

    test('passes later data and errors to the callbacks', () async {
      final subject = _Subject();
      final controller = StreamController<int>();
      final values = <int>[];
      final errors = <Object>[];
      final stacks = <StackTrace>[];

      final future = subject.deriveStream(
        controller.stream,
        values.add,
        onError: (error, stackTrace) {
          errors.add(error);
          stacks.add(stackTrace);
        },
      );

      controller.add(1);
      await future;
      controller.add(2);
      await pumpEventQueue();
      expect(values, [1, 2]);

      final error = StateError('later');
      final stack = StackTrace.fromString('#0 later stack');
      controller.addError(error, stack);
      await pumpEventQueue();
      expect(errors, [same(error)]);
      expect(stacks.single.toString(), stack.toString());

      await controller.close();
    });

    test('fails the future on initial error without cancelling', () async {
      final subject = _Subject();
      final controller = StreamController<int>();
      final values = <int>[];
      final error = StateError('initial');
      final stack = StackTrace.fromString('#0 initial stack');

      final future = subject.deriveStream(controller.stream, values.add);

      controller.addError(error, stack);
      Object? caught;
      StackTrace? caughtStack;
      try {
        await future;
        fail('expected deriveStream to fail');
      } catch (e, s) {
        caught = e;
        caughtStack = s;
      }

      expect(caught, same(error));
      expect(caughtStack.toString(), stack.toString());
      expect(controller.hasListener, isTrue);

      controller.add(42);
      await pumpEventQueue();
      expect(values, [42]);

      await controller.close();
    });

    test(
      'passes an initial error to onError and continues when handled',
      () async {
        final subject = _Subject();
        final controller = StreamController<int>();
        final values = <int>[];
        final errors = <Object>[];
        final stacks = <StackTrace>[];
        final error = StateError('initial');
        final stack = StackTrace.fromString('#0 initial stack');

        final future = subject.deriveStream(
          controller.stream,
          values.add,
          onError: (error, stackTrace) {
            errors.add(error);
            stacks.add(stackTrace);
          },
        );

        controller.addError(error, stack);
        await expectLater(future, completes);
        expect(errors, [same(error)]);
        expect(stacks.single.toString(), stack.toString());
        expect(controller.hasListener, isTrue);

        controller.add(42);
        await pumpEventQueue();
        expect(values, [42]);

        final laterError = StateError('later');
        controller.addError(laterError, stack);
        await pumpEventQueue();
        expect(errors, [same(error), same(laterError)]);

        await controller.close();
      },
    );

    test('fails the future when an initial onError handler throws', () async {
      final subject = _Subject();
      final controller = StreamController<int>();
      final handlerError = StateError('handler');
      final future = subject.deriveStream(
        controller.stream,
        (_) {},
        onError: (_, _) => throw handlerError,
      );

      controller.addError(StateError('initial'));
      await expectLater(future, throwsA(same(handlerError)));
      await controller.close();
    });

    test('fails when the stream closes before an event', () async {
      final subject = _Subject();
      final controller = StreamController<int>();
      final future = subject.deriveStream(controller.stream, (_) {});

      await controller.close();
      await expectLater(future, throwsStateError);
    });

    test('completes the future when the initial callback throws', () async {
      final subject = _Subject();
      final errors = <Object>[];

      final future = runZonedGuarded<Future<void>>(
        () async {
          final controller = StreamController<int>();
          final future = subject.deriveStream(controller.stream, (_) {
            throw StateError('callback');
          });
          controller.add(1);
          await future.timeout(const Duration(seconds: 1));
          await controller.close();
        },
        (error, _) {
          errors.add(error);
        },
      );

      await future;
      await pumpEventQueue();
      expect(errors, [isA<StateError>()]);
    });

    test('disposal fails a pending future and cancels the stream', () async {
      final subject = _Subject();
      final controller = StreamController<int>();
      final future = subject.deriveStream(controller.stream, (_) {});

      subject.disposeSubscriptions();
      await expectLater(future, throwsA(isA<SubscriptionDisposed>()));
      await pumpEventQueue();
      expect(controller.hasListener, isFalse);

      controller.add(1);
      await controller.close();
    });

    test('fails after disposal without subscribing', () async {
      final subject = _Subject();
      subject.disposeSubscriptions();
      final controller = StreamController<int>();

      final future = subject.deriveStream(controller.stream, (_) {});
      expect(controller.hasListener, isFalse);
      await expectLater(future, throwsA(isA<SubscriptionDisposed>()));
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

    test(
      'logs and fails deriveStream initial errors with call site context',
      () async {
        final subject = _Subject();
        final controller = StreamController<int>();
        final error = StateError('boom');
        final stack = StackTrace.fromString('#0 derive initial error stack');

        final future = _deriveWithDefaultLogging(subject, controller.stream);
        controller.addError(error, stack);
        await expectLater(future, throwsA(same(error)));

        expect(writer.statements, hasLength(1));
        final statement = writer.statements.single;
        _expectCallerContext(statement, scope: '_deriveWithDefaultLogging');
        expect(statement.error, contains('Bad state: boom'));
        expect(statement.stackTrace, stack.toString());

        await controller.close();
      },
    );

    test(
      'logs and rethrows deriveStream later errors with call site context',
      () async {
        final subject = _Subject();
        final error = StateError('boom');
        final stack = StackTrace.fromString('#0 derive error stack');
        final zoneErrors = <Object>[];

        await runZonedGuarded<Future<void>>(() async {
          final controller = StreamController<int>();
          final future = _deriveWithDefaultLogging(subject, controller.stream);
          controller.add(1);
          await future;
          controller.addError(error, stack);
          await pumpEventQueue();
          await controller.close();
        }, (error, _) => zoneErrors.add(error));

        expect(zoneErrors, [same(error)]);
        expect(writer.statements, hasLength(1));
        final statement = writer.statements.single;
        _expectCallerContext(statement, scope: '_deriveWithDefaultLogging');
        expect(statement.error, contains('Bad state: boom'));
        expect(statement.stackTrace, stack.toString());
      },
    );
  });
}

void _subscribeWithDefaultLogging(
  SubscriptionMixin subject,
  Stream<int> stream,
) {
  subject.subscribeStream(stream, (_) {});
}

Future<void> _deriveWithDefaultLogging(
  SubscriptionMixin subject,
  Stream<int> stream,
) {
  return subject.deriveStream(stream, (_) {});
}

void _expectCallerContext(LogStatement statement, {required String scope}) {
  expect(statement.filename, 'subscription_mixin_test.dart');
  expect(statement.scope, contains(scope));
  expect(statement.scope, isNot(contains('subscription_mixin.dart')));
}
