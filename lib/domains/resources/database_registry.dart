import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';

typedef DatabaseOpener<T extends GeneratedDatabase> = T Function(String path);

class DatabaseRegistry<T extends GeneratedDatabase> {
  DatabaseRegistry(this.resourceType, this._open);

  final ResourceType resourceType;
  final DatabaseOpener<T> _open;
  final _resourceService = getIt<ResourceService>();
  final Map<String, Future<_DatabaseHandle<T>?>> _entries = {};

  Future<({_DatabaseHandle<T> handle, Future<_DatabaseHandle<T>?> entry})>
  _checkout(String id) async {
    while (true) {
      final entry = _entries[id] ?? _startOpen(id);
      final handle = await entry;
      if (handle == null) continue;
      if (!identical(_entries[id], entry)) continue;
      handle.checkout();
      return (handle: handle, entry: entry);
    }
  }

  Future<_DatabaseHandle<T>?> _startOpen(String id) {
    late final Future<_DatabaseHandle<T>?> entry;
    entry = _openHandle(id).then<_DatabaseHandle<T>?>(
      (handle) => handle,
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_entries[id], entry)) {
          _entries.remove(id);
        }
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
    _entries[id] = entry;
    return entry;
  }

  Future<_DatabaseHandle<T>> _openHandle(String id) async {
    final resourceHandle = await _resourceService.getResourceHandle(
      resourceType,
      id,
      onChange: (_) => _invalidate(id),
    );

    try {
      return _DatabaseHandle(_open(resourceHandle.path), resourceHandle);
    } catch (_) {
      resourceHandle.close();
      if (!await File(resourceHandle.path).exists()) {
        throw ResourceMissingException(resourceType, id);
      }
      rethrow;
    }
  }

  Future<void> _invalidate(String id) {
    final current = _entries[id];
    if (current == null) return Future.value();

    late final Future<_DatabaseHandle<T>?> closing;
    closing = current
        .then<_DatabaseHandle<T>?>((handle) async {
          if (handle != null) {
            await handle.retire();
          }
          return null;
        }, onError: (Object _, StackTrace _) async => null)
        .whenComplete(() {
          if (identical(_entries[id], closing)) {
            _entries.remove(id);
          }
        });
    _entries[id] = closing;
    return closing.then((_) {});
  }

  Future<R> query<R>(String id, Future<R> Function(T database) query) async {
    final (:handle, :entry) = await _checkout(id);
    try {
      return await query(handle.database);
    } catch (_) {
      final path = handle.path;
      if (identical(_entries[id], entry)) {
        unawaited(_invalidate(id));
      }
      if (!await File(path).exists()) {
        throw ResourceMissingException(resourceType, id);
      }
      rethrow;
    } finally {
      handle.release();
    }
  }
}

class _DatabaseHandle<T extends GeneratedDatabase> {
  _DatabaseHandle(this.database, this.resourceHandle);

  final T database;
  final ResourceHandle resourceHandle;
  int _leases = 0;
  bool _retired = false;
  Completer<void>? _drained;
  Future<void>? _closeFuture;

  String get path => resourceHandle.path;

  void checkout() {
    if (_retired) {
      throw StateError('Cannot check out a retired database handle');
    }
    _leases++;
  }

  void release() {
    assert(_leases > 0);
    _leases--;
    if (_leases == 0) {
      final drained = _drained;
      _drained = null;
      drained?.complete();
    }
  }

  Future<void> retire() {
    _retired = true;
    return _closeFuture ??= _closeWhenDrained();
  }

  Future<void> _closeWhenDrained() async {
    if (_leases > 0) {
      final drained = Completer<void>();
      _drained = drained;
      await drained.future;
    }
    try {
      await database.close();
    } catch (_) {
    } finally {
      resourceHandle.close();
    }
  }
}
