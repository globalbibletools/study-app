import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/domains/settings/setting.dart';
import 'package:gbt/domains/settings/settings_repository.dart';

void main() {
  test('notifies only on changes, respecting custom equality', () async {
    final persisted = <List<int>>[];
    final setting = Setting<List<int>>(
      const [1],
      defaultValue: const [1],
      persist: (value) async => persisted.add(List.of(value!)),
      normalize: List<int>.unmodifiable,
      equals: listEquals,
    );
    var notifications = 0;
    setting.addListener(() => notifications++);

    await setting.set([1]);
    expect(notifications, 0);
    expect(persisted, isEmpty);

    await setting.set([2]);
    expect(notifications, 1);
    expect(setting.value, [2]);
    expect(persisted, [
      [2],
    ]);

    await setting.set([2]);
    expect(notifications, 1);
    expect(persisted, [
      [2],
    ]);

    await setting.set([1]);
    expect(notifications, 2);
    expect(persisted, [
      [2],
      [1],
    ]);
  });

  test(
    'updates the value optimistically before persistence completes',
    () async {
      final gate = Completer<void>();
      final persisted = <int>[];
      final setting = Setting<int>(
        0,
        defaultValue: 0,
        persist: (value) async {
          await gate.future;
          persisted.add(value!);
        },
      );
      var notifications = 0;
      setting.addListener(() => notifications++);

      final pending = setting.set(1);

      expect(setting.value, 1);
      expect(notifications, 1);
      expect(persisted, isEmpty);

      gate.complete();
      await pending;

      expect(setting.value, 1);
      expect(persisted, [1]);
    },
  );

  test('collapses rapid sets to the latest value with one write', () async {
    final queue = SerialQueue();
    final unblock = Completer<void>();
    unawaited(queue.run(() => unblock.future));
    final persisted = <int>[];
    final setting = Setting<int>(
      0,
      defaultValue: 0,
      persist: (value) async => persisted.add(value!),
      queue: queue,
    );
    var notifications = 0;
    setting.addListener(() => notifications++);

    final first = setting.set(1);
    final second = setting.set(2);
    final third = setting.set(2);
    expect(setting.value, 2);
    expect(notifications, 2);

    unblock.complete();
    await Future.wait([first, second, third]);

    expect(persisted, [2]);
    expect(setting.value, 2);
  });

  test(
    'skips persistence when rapid sets return to the persisted value',
    () async {
      final queue = SerialQueue();
      final unblock = Completer<void>();
      unawaited(queue.run(() => unblock.future));
      final persisted = <int>[];
      final setting = Setting<int>(
        0,
        defaultValue: 0,
        persist: (value) async => persisted.add(value!),
        queue: queue,
      );

      final first = setting.set(1);
      final second = setting.set(0);

      unblock.complete();
      await Future.wait([first, second]);

      expect(persisted, isEmpty);
      expect(setting.value, 0);
    },
  );

  test(
    'normalizes initial and subsequent values before comparing or persisting',
    () async {
      final persisted = <double>[];
      final setting = Setting<double>(
        1.08,
        defaultValue: 1.0,
        persist: (value) async => persisted.add(value!),
        normalize: SettingsRepository.normalizeFontScale,
      );
      var notifications = 0;
      setting.addListener(() => notifications++);

      expect(setting.value, 1.1);

      await setting.set(1.12);
      expect(setting.value, 1.1);
      expect(notifications, 0);
      expect(persisted, isEmpty);

      await setting.set(1.34);
      expect(setting.value, 1.3);
      expect(notifications, 1);
      expect(persisted, [1.3]);

      await setting.set(3.0);
      expect(setting.value, 1.5);
      expect(notifications, 2);
      expect(persisted, [1.3, 1.5]);
    },
  );

  test('clear resets to the default and removes persistence once', () async {
    final queue = SerialQueue();
    final unblock = Completer<void>();
    unawaited(queue.run(() => unblock.future));
    final operations = <int?>[];
    final setting = Setting<int>(
      1,
      defaultValue: 0,
      persist: (value) async => operations.add(value),
      queue: queue,
    );
    var notifications = 0;
    setting.addListener(() => notifications++);

    final first = setting.set(2);
    final second = setting.clear();
    final third = setting.clear();

    expect(setting.value, 0);
    expect(notifications, 2);

    unblock.complete();
    await Future.wait([first, second, third]);

    expect(operations, [null]);
    expect(setting.value, 0);
  });

  test('latest operation wins across clear and set', () async {
    final queue = SerialQueue();
    final unblock = Completer<void>();
    unawaited(queue.run(() => unblock.future));
    final operations = <int?>[];
    final setting = Setting<int>(
      0,
      defaultValue: 0,
      persist: (value) async => operations.add(value),
      queue: queue,
    );

    final clear = setting.clear();
    final set = setting.set(3);
    expect(setting.value, 3);

    unblock.complete();
    await Future.wait([clear, set]);

    expect(operations, [3]);
    expect(setting.value, 3);
  });

  test('nullable settings without a default clear to null', () async {
    final operations = <String?>[];
    final setting = Setting<String?>(
      'value',
      persist: (value) async => operations.add(value),
    );
    var notifications = 0;
    setting.addListener(() => notifications++);

    await setting.clear();

    expect(setting.value, isNull);
    expect(notifications, 1);
    expect(operations, [null]);
  });
}
