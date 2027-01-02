import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';

mixin SerializedCommandsMixin on ChangeNotifier {
  final _serializedCommands = SerialQueue();
  Future<void>? _disposeFuture;
  bool _disposalStarted = false;
  bool _tornDown = false;

  @protected
  Future<T> run<T>(Future<T> Function() action) {
    return _serializedCommands.run(action);
  }

  @protected
  SerialQueue get commandQueue => _serializedCommands;

  @protected
  Future<T> runCoalesced<T>(Object key, Future<T> Function() action) {
    return _serializedCommands.runCoalesced(key, action);
  }

  @protected
  Future<T> runUnique<T>(Object key, Future<T> Function() action) {
    return _serializedCommands.runUnique(key, action);
  }

  @protected
  Future<T> runDeferred<T>(Future<T> Function() action) {
    return _serializedCommands.runDeferred(action);
  }

  @protected
  void completeDeferred() {
    _serializedCommands.completeDeferred();
  }

  @protected
  void setState(VoidCallback fn, {bool notify = true}) {
    if (_tornDown) return;
    fn();
    if (notify) notifyListeners();
  }

  @protected
  void disposeInputs() {}

  @protected
  void disposeResources() {}

  @override
  // super.dispose() is deferred until the command queue drains in _dispose().
  // ignore: must_call_super
  void dispose() {
    if (_disposalStarted) return;
    unawaited(disposeAsync());
  }

  Future<void> disposeAsync() {
    final existing = _disposeFuture;
    if (existing != null) return existing;

    final completer = Completer<void>();
    _disposeFuture = completer.future;
    _disposalStarted = true;
    unawaited(() async {
      try {
        await _dispose();
        if (!completer.isCompleted) completer.complete();
      } catch (error, stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      }
    }());
    return _disposeFuture!;
  }

  Future<void> _dispose() async {
    final closeFuture = _serializedCommands.close();
    try {
      disposeInputs();
      await closeFuture;
    } finally {
      _tornDown = true;
      try {
        disposeResources();
      } finally {
        super.dispose();
      }
    }
  }
}
