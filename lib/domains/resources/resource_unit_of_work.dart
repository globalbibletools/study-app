import 'dart:async';

import 'package:gbt/domains/resources/resource_database.dart';
import 'package:gbt/domains/resources/resource_language_repository.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/services/service_locator.dart';

final Object _unitOfWorkZoneKey = Object();

class ResourceUnitOfWork {
  ResourceUnitOfWork._(ResourceDatabase database)
    : _resources = ResourceRepository(database),
      _languages = ResourceLanguageRepository(database);

  final ResourceRepository _resources;
  final ResourceLanguageRepository _languages;

  bool _closed = false;

  ResourceRepository get resources {
    _ensureOpen();
    return _resources;
  }

  ResourceLanguageRepository get languages {
    _ensureOpen();
    return _languages;
  }

  static Future<T> run<T>(
    Future<T> Function(ResourceUnitOfWork uow) action,
  ) async {
    final database = getIt<ResourceDatabase>();
    if (identical(Zone.current[_unitOfWorkZoneKey], database)) {
      throw StateError('Resource units of work cannot be nested');
    }

    await database.executor.ensureOpen(database);
    return database.transaction(() async {
      final unitOfWork = ResourceUnitOfWork._(database);
      return runZoned<Future<T>>(() async {
        try {
          return await action(unitOfWork);
        } finally {
          unitOfWork._close();
        }
      }, zoneValues: {_unitOfWorkZoneKey: database});
    });
  }

  void _close() {
    _closed = true;
  }

  void _ensureOpen() {
    if (_closed) {
      throw StateError('Resource unit of work is closed');
    }
  }
}
