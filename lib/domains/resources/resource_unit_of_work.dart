part of 'resource_repository.dart';

class ResourceUnitOfWorkRepository with _ResourceReads {
  ResourceUnitOfWorkRepository._(this._database);

  @override
  final ResourceDatabase _database;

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
    List<Resource> resources,
  ) async {
    _ensureOpen();
    final table = _database.resourceTable;
    await _database.batch((batch) {
      batch.update(
        table,
        ResourceTableCompanion(serverState: Value(ServerState.removed.name)),
        where: (r) => r.resourceType.equals(resourceType.name),
      );

      for (final resource in resources) {
        final details = resource.installableDetails;
        final depth = '/'.allMatches(resource.id).length;
        batch.insert(
          table,
          ResourceTableCompanion(
            id: Value(resource.id),
            resourceType: Value(resourceType.name),
            serverState: Value(details?.serverState.name),
            installState: Value(details?.installState.name),
            serverUpdatedAt: Value(details?.serverUpdatedAt),
            localUpdatedAt: Value(details?.localUpdatedAt),
            sha256: Value(details?.sha256),
            size: Value(details?.size),
            url: Value(details?.url),
            resourceName: Value(resource.resourceName),
            creatorName: Value(resource.creatorName),
            depth: Value(depth),
            langCode: Value(resource.langCode),
          ),
          mode: InsertMode.insertOrIgnore,
        );
        batch.update(
          table,
          ResourceTableCompanion(
            serverState: Value(details?.serverState.name),
            serverUpdatedAt: Value(details?.serverUpdatedAt),
            sha256: Value(details?.sha256),
            size: Value(details?.size),
            url: Value(details?.url),
            resourceName: Value(resource.resourceName),
            creatorName: Value(resource.creatorName),
            depth: Value(depth),
            langCode: Value(resource.langCode),
          ),
          where: (r) =>
              r.id.equals(resource.id) &
              r.resourceType.equals(resourceType.name),
        );
      }
    });
  }

  Future<void> replaceLanguagesFromManifest(
    List<ResourceLanguage> languages,
  ) async {
    _ensureOpen();
    final table = _database.languageTable;
    await _database.batch((batch) {
      if (languages.isEmpty) {
        batch.deleteAll(table);
      } else {
        final codes = languages.map((language) => language.code).toList();
        batch.deleteWhere(table, (l) => l.code.isNotIn(codes));
      }

      for (final language in languages) {
        final companion = LanguageTableCompanion(
          code: Value(language.code),
          name: Value(language.name),
          textDirection: Value(language.textDirection.name),
        );
        batch.insert(table, companion, mode: InsertMode.insertOrIgnore);
        batch.update(
          table,
          LanguageTableCompanion(
            name: Value(language.name),
            textDirection: Value(language.textDirection.name),
          ),
          where: (l) => l.code.equals(language.code),
        );
      }
    });
  }

  Future<void> setInstallState(
    ResourceType resourceType,
    String id,
    InstallState installState,
  ) async {
    _ensureOpen();
    final state = installState.name;
    await _database.customUpdate(
      '''
        update resource set
          install_state = ?,
          local_updated_at = case when ? = 'installed'
            then server_updated_at else null end
        where resource_type = ? and id = ?;
      ''',
      variables: [
        Variable<String>(state),
        Variable<String>(state),
        Variable<String>(resourceType.name),
        Variable<String>(id),
      ],
      updates: {_database.resourceTable},
      updateKind: UpdateKind.update,
    );
  }
}
