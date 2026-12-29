import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gbt/services/logging/caller.dart';
import 'package:gbt/services/logging/log.dart' as log;

typedef StreamErrorHandler = void Function(Object error, StackTrace stackTrace);

class SubscriptionDisposed implements Exception {
  const SubscriptionDisposed();

  @override
  String toString() => 'SubscriptionDisposed';
}

mixin SubscriptionMixin {
  final Set<StreamSubscription<dynamic>> _streamSubscriptions = {};
  final List<_ListenableSubscription> _listenableSubscriptions = [];
  final Set<Completer<void>> _pendingDerives = {};
  bool _subscriptionsDisposed = false;

  Future<void> deriveStream<T>(
    Stream<T> stream,
    void Function(T value) onData, {
    StreamErrorHandler? onError,
  }) {
    if (_subscriptionsDisposed) {
      return Future<void>.error(const SubscriptionDisposed());
    }

    final caller = _captureCaller();
    final errorHandler =
        onError ?? _defaultErrorHandler(caller.filename, caller.scope);
    final completer = Completer<void>();
    _pendingDerives.add(completer);
    var awaitingInitial = true;
    var done = false;
    StreamSubscription<T>? subscription;

    void settleInitial() {
      if (!awaitingInitial) return;
      awaitingInitial = false;
      _pendingDerives.remove(completer);
      if (!completer.isCompleted) completer.complete();
    }

    void failInitial(Object error, StackTrace stackTrace) {
      if (!awaitingInitial) return;
      awaitingInitial = false;
      _pendingDerives.remove(completer);
      if (!completer.isCompleted) {
        completer.completeError(error, stackTrace);
      }
    }

    subscription = stream.listen(
      (value) {
        if (awaitingInitial) {
          try {
            onData(value);
          } finally {
            settleInitial();
          }
          return;
        }
        onData(value);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (awaitingInitial) {
          try {
            errorHandler(error, stackTrace);
          } catch (handlerError, handlerStack) {
            failInitial(handlerError, handlerStack);
            return;
          }
          settleInitial();
          return;
        }
        errorHandler(error, stackTrace);
      },
      onDone: () {
        done = true;
        final created = subscription;
        if (created != null) _streamSubscriptions.remove(created);
        if (awaitingInitial) {
          failInitial(
            StateError('Stream closed before emitting an event'),
            StackTrace.current,
          );
        }
      },
      cancelOnError: false,
    );

    final created = subscription;
    if (!done) {
      if (_subscriptionsDisposed) {
        _cancelSubscription(created);
      } else {
        _streamSubscriptions.add(created);
      }
    }

    return completer.future;
  }

  StreamSubscription<T>? subscribeStream<T>(
    Stream<T> stream,
    void Function(T value) onData, {
    StreamErrorHandler? onError,
  }) {
    if (_subscriptionsDisposed) return null;

    final caller = _captureCaller();
    final errorHandler =
        onError ?? _defaultErrorHandler(caller.filename, caller.scope);
    var done = false;
    StreamSubscription<T>? subscription;

    subscription = stream.listen(
      onData,
      onError: errorHandler,
      onDone: () {
        done = true;
        final created = subscription;
        if (created != null) _streamSubscriptions.remove(created);
      },
      cancelOnError: false,
    );

    final created = subscription;
    if (done) return null;
    if (_subscriptionsDisposed) {
      _cancelSubscription(created);
      return null;
    }
    _streamSubscriptions.add(created);
    return created;
  }

  void cancelSubscription(StreamSubscription<dynamic> subscription) {
    _streamSubscriptions.remove(subscription);
    _cancelSubscription(subscription);
  }

  void subscribeListenable(Listenable listenable, VoidCallback onChanged) {
    if (_subscriptionsDisposed) return;
    listenable.addListener(onChanged);
    _listenableSubscriptions.add(
      _ListenableSubscription(listenable, onChanged),
    );
  }

  void disposeSubscriptions() {
    if (_subscriptionsDisposed) return;
    _subscriptionsDisposed = true;

    for (final entry in _listenableSubscriptions) {
      entry.listenable.removeListener(entry.onChanged);
    }
    _listenableSubscriptions.clear();

    final subscriptions = _streamSubscriptions.toList();
    _streamSubscriptions.clear();
    for (final subscription in subscriptions) {
      _cancelSubscription(subscription);
    }

    final pending = _pendingDerives.toList();
    _pendingDerives.clear();
    const error = SubscriptionDisposed();
    for (final completer in pending) {
      if (!completer.isCompleted) completer.completeError(error);
    }
  }

  StreamErrorHandler _defaultErrorHandler(String filename, String scope) {
    return (error, stackTrace) {
      log.error(
        'Stream subscription error',
        error: error,
        stackTrace: stackTrace,
        filename: filename,
        scope: scope,
      );
      Error.throwWithStackTrace(error, stackTrace);
    };
  }

  void _cancelSubscription(StreamSubscription<dynamic> subscription) {
    unawaited(subscription.cancel().then<void>((_) {}, onError: (Object _) {}));
  }

  Caller _captureCaller() {
    return Caller.current(
      ignorePaths: const ['rxutils/subscription_mixin.dart'],
    );
  }
}

class _ListenableSubscription {
  const _ListenableSubscription(this.listenable, this.onChanged);

  final Listenable listenable;
  final VoidCallback onChanged;
}
