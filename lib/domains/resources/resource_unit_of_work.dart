part of 'resource_repository.dart';

class ResourceUnitOfWorkRepository with _ResourceReads {
  ResourceUnitOfWorkRepository._(this._database);

  @override
  final ResourceDatabase _database;
}

class ResourceUnitOfWork {
  ResourceUnitOfWork._(this._repository, this.resources);

  final ResourceRepository _repository;
  final ResourceUnitOfWorkRepository resources;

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
    await _repository._replaceResourcesFromManifest(resourceType, entries);
  }

  Future<void> replaceLanguagesFromManifest(
    List<ResourceLanguage> languages,
  ) async {
    _ensureOpen();
    await _repository._replaceLanguagesFromManifest(languages);
  }

  Future<void> setInstallState(
    ResourceType resourceType,
    String id,
    InstallState installState,
  ) async {
    _ensureOpen();
    await _repository._setInstallState(resourceType, id, installState);
  }
}
