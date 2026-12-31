import 'package:drift/drift.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/domains/resources/resource_database.dart';

class ResourceRepository {
  ResourceRepository(this._database, {required void Function() ensureNotClosed})
    : _ensureNotClosed = ensureNotClosed;

  final ResourceDatabase _database;
  final void Function() _ensureNotClosed;

  Future<void> replaceResourcesFromManifest(
    ResourceType resourceType,
    List<Resource> resources,
  ) async {
    _ensureNotClosed();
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

  Future<void> setInstallState(
    ResourceType resourceType,
    String id,
    InstallState installState,
  ) async {
    _ensureNotClosed();
    final table = _database.resourceTable;
    final row =
        await (_database.select(table)
              ..where(
                (r) =>
                    r.resourceType.equals(resourceType.name) & r.id.equals(id),
              )
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return;

    await (_database.update(table)..where(
          (r) => r.resourceType.equals(resourceType.name) & r.id.equals(id),
        ))
        .write(
          ResourceTableCompanion(
            installState: Value(installState.name),
            localUpdatedAt: Value(
              installState == InstallState.installed
                  ? row.serverUpdatedAt
                  : null,
            ),
          ),
        );
  }

  Future<bool> isInstalled(ResourceType resourceType, String id) async {
    _ensureNotClosed();
    final row =
        await (_database.select(_database.resourceTable)
              ..where(
                (r) =>
                    r.resourceType.equals(resourceType.name) & r.id.equals(id),
              )
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return false;
    return row.installState == InstallState.installed.name;
  }

  Future<Resource?> getResource(ResourceType resourceType, String id) async {
    _ensureNotClosed();
    final row =
        await (_database.select(_database.resourceTable)
              ..where(
                (r) =>
                    r.resourceType.equals(resourceType.name) & r.id.equals(id),
              )
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _mapResource(row);
  }

  Future<String?> getResourceVersion(
    ResourceType resourceType,
    String id,
  ) async {
    _ensureNotClosed();
    final row =
        await (_database.select(_database.resourceTable)
              ..where(
                (r) =>
                    r.resourceType.equals(resourceType.name) & r.id.equals(id),
              )
              ..limit(1))
            .getSingleOrNull();
    return row?.serverUpdatedAt;
  }

  Resource _mapResource(ResourceRow row) {
    return _resourceFromFields(
      id: row.id,
      resourceType: row.resourceType,
      serverState: row.serverState,
      installState: row.installState,
      serverUpdatedAt: row.serverUpdatedAt,
      localUpdatedAt: row.localUpdatedAt,
      sha256: row.sha256,
      size: row.size,
      url: row.url,
      resourceName: row.resourceName,
      creatorName: row.creatorName,
      langCode: row.langCode,
    );
  }

  Resource _resourceFromFields({
    required String id,
    required String resourceType,
    required String? serverState,
    required String? installState,
    required String? serverUpdatedAt,
    required String? localUpdatedAt,
    required String? sha256,
    required int? size,
    required String? url,
    required String resourceName,
    required String? creatorName,
    required String? langCode,
  }) {
    final hasInstallable =
        size != null &&
        sha256 != null &&
        url != null &&
        serverUpdatedAt != null &&
        installState != null &&
        serverState != null;

    final installableDetails = hasInstallable
        ? InstallableDetails(
            size: size,
            sha256: sha256,
            url: url,
            installState: InstallState.values.firstWhere(
              (state) => state.name == installState,
              orElse: () => InstallState.notInstalled,
            ),
            serverState: ServerState.values.firstWhere(
              (state) => state.name == serverState,
              orElse: () => ServerState.removed,
            ),
            serverUpdatedAt: serverUpdatedAt,
            localUpdatedAt: localUpdatedAt,
          )
        : null;

    return Resource(
      id: id,
      type: ResourceType.values.firstWhere((type) => type.name == resourceType),
      resourceName: resourceName,
      creatorName: creatorName,
      installableDetails: installableDetails,
      langCode: langCode,
    );
  }
}
