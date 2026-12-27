part of 'resource_repository.dart';

class ResourceUnitOfWork {
  ResourceUnitOfWork._(this.resources);

  final ResourceRepository resources;

  bool _closed = false;

  void _close() {
    _closed = true;
  }

  void _ensureOpen() {
    if (_closed) {
      throw StateError('Resource unit of work is closed');
    }
  }

  Future<void> replaceResourcesFromManifest(
    ResourceType resourceType,
    List<Resource> entries,
  ) async {
    _ensureOpen();
    await resources._replaceResourcesFromManifest(resourceType, entries);
  }

  Future<void> replaceLanguagesFromManifest(
    List<ResourceLanguage> languages,
  ) async {
    _ensureOpen();
    await resources._replaceLanguagesFromManifest(languages);
  }

  Future<void> setInstallState(
    ResourceType resourceType,
    String id,
    InstallState installState,
  ) async {
    _ensureOpen();
    await resources._setInstallState(resourceType, id, installState);
  }
}

class _UnitOfWorkResourceRepository extends ResourceRepository {
  _UnitOfWorkResourceRepository(super._database) : super._();

  @override
  Future<T> unitOfWork<T>(Future<T> Function(ResourceUnitOfWork uow) action) {
    throw StateError('Resource units of work cannot be nested');
  }

  @override
  Stream<List<Resource>> watchResourcesByType(
    ResourceType resourceType, {
    bool includeRemoved = true,
    String? langCode,
  }) {
    throw StateError(
      'Watch streams cannot be created inside a resource unit of work',
    );
  }

  @override
  Stream<List<ResourceLanguage>> watchLanguages() {
    throw StateError(
      'Watch streams cannot be created inside a resource unit of work',
    );
  }

  @override
  Stream<OutdatedResourceCounts> watchOutdatedResourceCounts() {
    throw StateError(
      'Watch streams cannot be created inside a resource unit of work',
    );
  }
}
