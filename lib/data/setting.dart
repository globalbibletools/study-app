import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';

typedef SettingPersist<T> = Future<void> Function(T? value);

T _identity<T>(T value) => value;

class Setting<T> extends ChangeNotifier implements ValueListenable<T> {
  Setting(
    T value, {
    required SettingPersist<T> persist,
    T? defaultValue,
    T Function(T value)? normalize,
    bool Function(T a, T b)? equals,
    SerialQueue? queue,
  }) : assert(
         defaultValue != null || null is T,
         'non-nullable settings need a defaultValue',
       ),
       _defaultValue = defaultValue,
       _value = (normalize ?? _identity)(value),
       _lastPersisted = (normalize ?? _identity)(value),
       _normalize = normalize ?? _identity,
       _equals = equals ?? _defaultEquals,
       _persist = persist,
       _queue = queue ?? SerialQueue();

  final SerialQueue _queue;
  final SettingPersist<T> _persist;
  final T? _defaultValue;
  final T Function(T value) _normalize;
  final bool Function(T a, T b) _equals;

  T _value;
  T _lastPersisted;
  bool _persistedRemoved = false;
  bool _pendingRemove = false;

  @override
  T get value => _value;

  Future<void> set(T value) {
    final next = _normalize(value);
    if (!_equals(_value, next)) {
      _value = next;
      notifyListeners();
    }
    _pendingRemove = false;
    return _queue.run(() async {
      if (_pendingRemove) return;
      final current = _value;
      if (!_persistedRemoved && _equals(current, _lastPersisted)) return;
      await _persist(current);
      _persistedRemoved = false;
      _lastPersisted = current;
    });
  }

  Future<void> clear() {
    final next = _normalize(_defaultValue as T);
    if (!_equals(_value, next)) {
      _value = next;
      notifyListeners();
    }
    _pendingRemove = true;
    return _queue.run(() async {
      if (!_pendingRemove || _persistedRemoved) return;
      await _persist(null);
      _persistedRemoved = true;
      _lastPersisted = next;
    });
  }

  static bool _defaultEquals<T>(T a, T b) => a == b;
}
