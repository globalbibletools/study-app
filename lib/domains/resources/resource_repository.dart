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

  Stream<Resource?> watchResource(ResourceType resourceType, String id) {
    final query = _database.select(_database.resourceTable)
      ..where((r) => r.resourceType.equals(resourceType.name) & r.id.equals(id))
      ..limit(1);
    return query
        .watchSingleOrNull()
        .map((row) => row == null ? null : _mapResource(row))
        .distinct(_resourcesEqual);
  }

  Stream<List<Resource>> watchResourcesByPath(
    ResourceType resourceType,
    List<PathMatcher> path,
  ) {
    if (path.isEmpty) {
      throw Exception('Cannot query resources with an empty path');
    }
    return _resourcesByPathQuery(resourceType, path)
        .watch()
        .map((rows) => rows.map(_mapResource).toList())
        .distinct(_resourceListsEqual);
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
    Future<T> Function(ResourceUnitOfWorkRepository uow) action,
  ) async {
    if (identical(Zone.current[_unitOfWorkZoneKey], _database)) {
      throw StateError('Resource units of work cannot be nested');
    }

    return _database.transaction(() async {
      final unitOfWork = ResourceUnitOfWorkRepository._(_database);
      return runZoned<Future<T>>(() async {
        try {
          return await action(unitOfWork);
        } finally {
          unitOfWork._close();
        }
      }, zoneValues: {_unitOfWorkZoneKey: _database});
    });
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

bool _resourcesEqual(Resource? a, Resource? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null) return false;
  if (a.id != b.id ||
      a.type != b.type ||
      a.resourceName != b.resourceName ||
      a.creatorName != b.creatorName ||
      a.langCode != b.langCode ||
      a.installableDetails?.serverState != b.installableDetails?.serverState ||
      a.installableDetails?.installState !=
          b.installableDetails?.installState ||
      a.installableDetails?.serverUpdatedAt !=
          b.installableDetails?.serverUpdatedAt ||
      a.installableDetails?.localUpdatedAt !=
          b.installableDetails?.localUpdatedAt ||
      a.installableDetails?.sha256 != b.installableDetails?.sha256 ||
      a.installableDetails?.size != b.installableDetails?.size ||
      a.installableDetails?.url != b.installableDetails?.url) {
    return false;
  }
  return (a.installableDetails == null) == (b.installableDetails == null);
}

bool _resourceListsEqual(List<Resource> a, List<Resource> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!_resourcesEqual(a[i], b[i])) return false;
  }
  return true;
}
