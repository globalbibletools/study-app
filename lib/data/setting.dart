import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';

typedef SettingPersist<T> = Future<void> Function(T value);

class Setting<T> extends ChangeNotifier implements ValueListenable<T> {
  Setting(
    T value, {
    required SettingPersist<T> persist,
    SerialQueue? queue,
    T Function(T value)? normalize,
    bool Function(T a, T b)? equals,
  }) : _normalize = normalize,
       _equals = equals ?? _defaultEquals,
       _value = normalize == null ? value : normalize(value),
       _lastPersisted = normalize == null ? value : normalize(value),
       _persist = persist,
       _queue = queue ?? SerialQueue();

  final SerialQueue _queue;
  final SettingPersist<T> _persist;
  final T Function(T value)? _normalize;
  final bool Function(T a, T b) _equals;

  T _value;
  T _lastPersisted;

  @override
  T get value => _value;

  Future<void> set(T value) {
    final next = _normalize == null ? value : _normalize(value);
    if (!_equals(_value, next)) {
      _value = next;
      notifyListeners();
    }
    return _queue.run(() async {
      final current = _value;
      if (_equals(current, _lastPersisted)) return;
      await _persist(current);
      _lastPersisted = current;
    });
  }

  static bool _defaultEquals<T>(T a, T b) => a == b;
}
