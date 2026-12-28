import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/asyncutils/serialized_commands_mixin.dart';

void main() {
  group('commands', () {
    test('serializes commands in submission order', () async {
      final viewModel = _TestViewModel();
      final release = Completer<void>();
      final events = <String>[];

      final first = viewModel.command(() async {
        events.add('first start');
        await release.future;
        events.add('first end');
      });
      final second = viewModel.command(() async {
        events.add('second');
      });

      await Future<void>.delayed(Duration.zero);
      expect(events, ['first start']);

      release.complete();
      await Future.wait([first, second]);
      expect(events, ['first start', 'first end', 'second']);

      await viewModel.disposeAsync();
    });

    test('runDeferred holds the queue until completeDeferred', () async {
      final viewModel = _TestViewModel();
      final events = <String>[];

      final first = viewModel.deferred(() async {
        events.add('first');
        return 1;
      });
      final second = viewModel.command(() async {
        events.add('second');
        return 2;
      });

      expect(await first, 1);
      expect(events, ['first']);

      viewModel.releaseDeferred();
      expect(await second, 2);
      expect(events, ['first', 'second']);

      await viewModel.disposeAsync();
    });
  });

  group('disposal', () {
    test('rejects pending commands and new submissions', () async {
      final viewModel = _TestViewModel();
      final release = Completer<void>();
      var pendingRan = false;
      var newRan = false;

      final current = viewModel.command(() => release.future);
      final pending = viewModel.command(() async {
        pendingRan = true;
      });
      final pendingExpectation = expectLater(
        pending,
        throwsA(isA<SerialQueueClosed>()),
      );

      viewModel.dispose();

      await expectLater(
        viewModel.command(() async {
          newRan = true;
        }),
        throwsA(isA<SerialQueueClosed>()),
      );

      release.complete();
      await current;
      await pendingExpectation;
      await viewModel.disposeAsync();

      expect(pendingRan, isFalse);
      expect(newRan, isFalse);
    });

    test('tears down inputs immediately and resources after drain', () async {
      final viewModel = _TestViewModel();
      final release = Completer<void>();

      final current = viewModel.command(() async {
        viewModel.events.add('command start');
        await release.future;
        viewModel.events.add('command end');
      });

      viewModel.dispose();

      expect(viewModel.events, ['command start', 'disposeInputs']);

      release.complete();
      await current;
      await viewModel.disposeAsync();

      expect(viewModel.events, [
        'command start',
        'disposeInputs',
        'command end',
        'disposeResources',
      ]);
    });

    test('runs final teardown after deferred commands drain', () async {
      final viewModel = _TestViewModel();
      final release = Completer<void>();
      final deferred = viewModel.deferred(() => release.future);

      viewModel.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(viewModel.events, ['disposeInputs']);

      release.complete();
      await deferred;
      await viewModel.disposeAsync();

      expect(viewModel.events, ['disposeInputs', 'disposeResources']);
    });

    test('completes a current deferred command on disposal', () async {
      final viewModel = _TestViewModel();
      final deferred = viewModel.deferred(() async => 42);

      expect(await deferred, 42);
      await viewModel.disposeAsync();

      expect(viewModel.events, ['disposeInputs', 'disposeResources']);
    });

    test(
      'allows notifications during drain and blocks them after teardown',
      () async {
        final viewModel = _TestViewModel();
        final release = Completer<void>();
        final notifications = <int>[];
        viewModel.addListener(() => notifications.add(viewModel.value));

        final current = viewModel.command(() async {
          await release.future;
          viewModel.update(() => viewModel.value = 1);
        });

        viewModel.dispose();
        expect(viewModel.value, 0);
        expect(notifications, isEmpty);

        release.complete();
        await current;
        await viewModel.disposeAsync();

        expect(viewModel.value, 1);
        expect(notifications, [1]);

        viewModel.update(() => viewModel.value = 2);
        expect(viewModel.value, 1);
        expect(notifications, [1]);
      },
    );

    test('setState with notify false skips notification', () async {
      final viewModel = _TestViewModel();
      var notifications = 0;
      viewModel.addListener(() => notifications++);

      viewModel.update(() => viewModel.value = 3, notify: false);

      expect(viewModel.value, 3);
      expect(notifications, 0);
      await viewModel.disposeAsync();
    });

    test('is idempotent and shares one disposal future', () async {
      final viewModel = _TestViewModel();

      final first = viewModel.disposeAsync();
      final second = viewModel.disposeAsync();
      viewModel.dispose();

      expect(identical(first, second), isTrue);
      await first;
      await viewModel.disposeAsync();

      expect(viewModel.events, ['disposeInputs', 'disposeResources']);
    });

    test('dispose shares the disposal started by disposeAsync', () async {
      final viewModel = _TestViewModel();

      viewModel.dispose();
      final disposal = viewModel.disposeAsync();
      viewModel.dispose();
      await disposal;

      expect(viewModel.events, ['disposeInputs', 'disposeResources']);
    });

    test('calls super.dispose when disposeResources throws', () async {
      final viewModel = _TestViewModel(throwOnResources: true);
      viewModel.addListener(() {});

      expect(viewModel.listening, isTrue);
      await expectLater(viewModel.disposeAsync(), throwsStateError);

      expect(viewModel.listening, isFalse);
      expect(viewModel.events, ['disposeInputs', 'disposeResources']);
    });
  });
}

class _TestViewModel extends ChangeNotifier with SerializedCommandsMixin {
  _TestViewModel({this.throwOnResources = false});

  final bool throwOnResources;
  final events = <String>[];
  int value = 0;

  bool get listening => hasListeners;

  Future<T> command<T>(Future<T> Function() action) => run(action);

  Future<T> deferred<T>(Future<T> Function() action) => runDeferred(action);

  void releaseDeferred() => completeDeferred();

  void update(VoidCallback fn, {bool notify = true}) {
    setState(fn, notify: notify);
  }

  @override
  void disposeInputs() {
    events.add('disposeInputs');
  }

  @override
  void disposeResources() {
    events.add('disposeResources');
    if (throwOnResources) throw StateError('resource teardown failed');
  }
}
