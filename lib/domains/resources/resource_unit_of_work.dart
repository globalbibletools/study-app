import 'package:gbt/domains/resources/resource_database.dart';
import 'package:gbt/domains/resources/resource_language_repository.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/services/service_locator.dart';

class ResourceUnitOfWork {
  ResourceUnitOfWork._(this.database) {
    resources = ResourceRepository(database, ensureNotClosed: _ensureNotClosed);
    languages = ResourceLanguageRepository(
      database,
      ensureNotClosed: _ensureNotClosed,
    );
  }

  static Future<ResourceUnitOfWork> open() async {
    final database = getIt<ResourceDatabase>();
    await database.executor.ensureOpen(database);
    return ResourceUnitOfWork._(database);
  }

  final ResourceDatabase database;
  late final ResourceRepository resources;
  late final ResourceLanguageRepository languages;

  bool _closed = false;

  void close() {
    _closed = true;
  }

  void _ensureNotClosed() {
    if (_closed) {
      throw StateError('Resource unit of work is closed');
    }
  }
}
