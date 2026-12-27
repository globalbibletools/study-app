import 'dart:async';

import 'package:drift/drift.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/domains/resources/resource_database.dart';
import 'package:gbt/domains/resources/resource_language.dart';

part 'resource_unit_of_work.dart';

final Object _unitOfWorkZoneKey = Object();

mixin _ResourceReads {
  ResourceDatabase get _database;

  Selectable<ResourceRow> _resourcesByTypeQuery(
    ResourceType resourceType, {
    required bool includeRemoved,
    required String? langCode,
  }) {
    final query = _database.select(_database.resourceTable);
    query.where((r) {
      var condition = r.resourceType.equals(resourceType.name);
      if (!includeRemoved) {
        condition =
            condition &
            (r.serverState.isNull() |
                r.serverState.equals(ServerState.removed.name).not());
      }
      if (langCode != null) {
        condition =
            condition & (r.langCode.equals(langCode) | r.langCode.isNull());
      }
      return condition;
    });
    return query;
  }

  Future<List<Resource>> getResourcesByType(
    ResourceType resourceType, {
    bool includeRemoved = true,
    String? langCode,
  }) async {
    final rows = await _resourcesByTypeQuery(
      resourceType,
      includeRemoved: includeRemoved,
      langCode: langCode,
    ).get();
    return rows.map(_mapResource).toList();
  }

  Future<List<Resource>> getResourcesByPath(
    ResourceType resourceType,
    List<PathMatcher> path,
  ) async {
    if (path.isEmpty) {
      throw Exception('Cannot query resources with an empty path');
    }
    final rows = await _resourcesByPathQuery(resourceType, path).get();
    return rows.map(_mapResource).toList();
  }

  Selectable<ResourceRow> _resourcesByPathQuery(
    ResourceType resourceType,
    List<PathMatcher> path,
  ) {
    final query = _database.select(_database.resourceTable);
    query.where(
      (r) =>
          r.resourceType.equals(resourceType.name) &
          _GlobExpression(r.id, Variable<String>(path.join('/'))) &
          r.depth.equals(path.length - 1),
    );
    return query;
  }

  Future<Resource?> getResource(ResourceType resourceType, String id) async {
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

  Selectable<LanguageRow> _languagesQuery() {
    final query = _database.select(_database.languageTable);
    query.orderBy([(l) => OrderingTerm.asc(l.name)]);
    return query;
  }

  Future<List<ResourceLanguage>> getLanguages() async {
    final rows = await _languagesQuery().get();
    return rows.map(_mapLanguage).toList();
  }

  Future<ResourceLanguage?> getLanguageForResource(
    ResourceType resourceType,
    String id,
  ) async {
    final resources = _database.resourceTable;
    final languages = _database.languageTable;
    final row =
        await (_database.select(languages).join([
                innerJoin(
                  resources,
                  resources.langCode.equalsExp(languages.code),
                ),
              ])
              ..where(
                resources.resourceType.equals(resourceType.name) &
                    resources.id.equals(id),
              )
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return null;
    return _mapLanguage(row.readTable(languages));
  }

  Future<bool> isInstalled(ResourceType resourceType, String id) async {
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

  Future<String?> getResourceVersion(
    ResourceType resourceType,
    String id,
  ) async {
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

  Future<OutdatedResourceCounts> getOutdatedResourceCounts() async {
    final query = _outdatedCountsQuery();
    final rows = await query.query.get();
    return _toOutdatedCounts(_mapOutdatedCounts(rows, query.count));
  }

  ({Selectable<TypedResult> query, Expression<int> count})
  _outdatedCountsQuery() {
    final resource = _database.resourceTable;
    final count = countAll();
    final query = _database.selectOnly(resource)
      ..addColumns([resource.resourceType, count])
      ..where(
        resource.serverState.equals(ServerState.available.name) &
            resource.installState.equals(InstallState.installed.name) &
            resource.localUpdatedAt.isNotNull() &
            resource.localUpdatedAt.equalsExp(resource.serverUpdatedAt).not(),
      )
      ..groupBy([resource.resourceType]);
    return (query: query, count: count);
  }

  Map<ResourceType, int> _mapOutdatedCounts(
    List<TypedResult> rows,
    Expression<int> count,
  ) {
    final resource = _database.resourceTable;
    final result = <ResourceType, int>{};
    for (final row in rows) {
      final typeName = row.read(resource.resourceType) ?? '';
      final type = ResourceType.values.firstWhere((t) => t.name == typeName);
      result[type] = row.read(count) ?? 0;
    }
    return result;
  }

  OutdatedResourceCounts _toOutdatedCounts(Map<ResourceType, int> byType) {
    final total = byType.values.fold(0, (sum, count) => sum + count);
    return OutdatedResourceCounts(total: total, byType: byType);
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

  ResourceLanguage _mapLanguage(LanguageRow row) {
    return _languageFromFields(
      code: row.code,
      name: row.name,
      textDirection: row.textDirection,
    );
  }

  ResourceLanguage _languageFromFields({
    required String code,
    required String name,
    required String textDirection,
  }) {
    return ResourceLanguage(
      code: code,
      name: name,
      textDirection: ResourceLanguageTextDirection.values.firstWhere(
        (direction) => direction.name == textDirection,
        orElse: () => ResourceLanguageTextDirection.ltr,
      ),
    );
  }
}

class ResourceRepository with _ResourceReads {
  ResourceRepository._(this._database);

  factory ResourceRepository() => ResourceRepository._(ResourceDatabase.open());

  factory ResourceRepository.inMemory() =>
      ResourceRepository._(ResourceDatabase.inMemory());

  factory ResourceRepository.withDatabase(ResourceDatabase database) =>
      ResourceRepository._(database);

  @override
  final ResourceDatabase _database;

  Stream<List<Resource>> watchResourcesByType(
    ResourceType resourceType, {
    bool includeRemoved = true,
    String? langCode,
  }) {
    return _resourcesByTypeQuery(
      resourceType,
      includeRemoved: includeRemoved,
      langCode: langCode,
    ).watch().map((rows) => rows.map(_mapResource).toList());
  }

  Stream<List<ResourceLanguage>> watchLanguages() {
    return _languagesQuery().watch().map(
      (rows) => rows.map(_mapLanguage).toList(),
    );
  }

  Stream<OutdatedResourceCounts> watchOutdatedResourceCounts() {
    final query = _outdatedCountsQuery();
    return query.query.watch().map(
      (rows) => _toOutdatedCounts(_mapOutdatedCounts(rows, query.count)),
    );
  }

  Future<T> unitOfWork<T>(
    Future<T> Function(ResourceUnitOfWork uow) action,
  ) async {
    if (identical(Zone.current[_unitOfWorkZoneKey], _database)) {
      throw StateError('Resource units of work cannot be nested');
    }

    return _database.transaction(() async {
      final unitOfWork = ResourceUnitOfWork._(
        this,
        ResourceUnitOfWorkRepository._(_database),
      );
      return runZoned<Future<T>>(() async {
        try {
          return await action(unitOfWork);
        } finally {
          unitOfWork._close();
        }
      }, zoneValues: {_unitOfWorkZoneKey: _database});
    });
  }

  Future<void> _replaceResourcesFromManifest(
    ResourceType resourceType,
    List<Resource> resources,
  ) async {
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

  Future<void> _replaceLanguagesFromManifest(
    List<ResourceLanguage> languages,
  ) async {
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

  Future<void> _setInstallState(
    ResourceType resourceType,
    String id,
    InstallState installState,
  ) async {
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

class _GlobExpression extends Expression<bool> {
  const _GlobExpression(this.target, this.pattern);

  final Expression<String> target;
  final Expression<String> pattern;

  @override
  Precedence get precedence => Precedence.comparisonEq;

  @override
  void writeInto(GenerationContext context) {
    writeInner(context, target);
    context.writeWhitespace();
    context.buffer.write('GLOB');
    context.writeWhitespace();
    writeInner(context, pattern);
  }

  @override
  int get hashCode => Object.hash(target, pattern);

  @override
  bool operator ==(Object other) {
    return other is _GlobExpression &&
        other.target == target &&
        other.pattern == pattern;
  }
}
