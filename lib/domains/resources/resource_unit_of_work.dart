import 'package:gbt/domains/resources/resource_database.dart';
import 'package:gbt/domains/resources/resource_language_repository.dart';
import 'package:gbt/domains/resources/resource_repository.dart';

class ResourceUnitOfWork {
  ResourceUnitOfWork(ResourceDatabase database) {
    resources = ResourceRepository(database, ensureOpen: _ensureOpen);
    languages = ResourceLanguageRepository(database, ensureOpen: _ensureOpen);
  }

  late final ResourceRepository resources;
  late final ResourceLanguageRepository languages;

  bool _closed = false;

  void close() {
    _closed = true;
  }

  void _ensureOpen() {
    if (_closed) {
      throw StateError('Resource unit of work is closed');
    }
  }
}
