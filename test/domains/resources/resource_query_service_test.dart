import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/domains/resources/resource_database.dart';
import 'package:gbt/domains/resources/resource_language.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_unit_of_work.dart';
import 'package:gbt/services/service_locator.dart';

Resource _resource({
  required String id,
  ResourceType type = ResourceType.gloss,
  String resourceName = 'Resource',
  String? creatorName,
  String? langCode,
  bool installable = true,
  ServerState serverState = ServerState.available,
  InstallState installState = InstallState.notInstalled,
  String serverUpdatedAt = '2026-01-01',
  String sha256 = 'abc',
  int size = 100,
  String? url,
  String? localUpdatedAt,
}) {
  return Resource(
    id: id,
    type: type,
    resourceName: resourceName,
    creatorName: creatorName,
    langCode: langCode,
    installableDetails: installable
        ? InstallableDetails(
            serverState: serverState,
            serverUpdatedAt: serverUpdatedAt,
            sha256: sha256,
            size: size,
            url: url ?? 'https://example.com/$id',
            installState: installState,
            localUpdatedAt: localUpdatedAt,
          )
        : null,
  );
}

ResourceLanguage _language(
  String code,
  String name, {
  ResourceLanguageTextDirection textDirection =
      ResourceLanguageTextDirection.ltr,
}) {
  return ResourceLanguage(code: code, name: name, textDirection: textDirection);
}

Future<void> _replaceResources(
  ResourceDatabase database,
  ResourceType resourceType,
  List<Resource> resources,
) {
  return ResourceUnitOfWork.run(
    (uow) =>
        uow.resources.replaceResourcesFromManifest(resourceType, resources),
  );
}

Future<void> _replaceLanguages(
  ResourceDatabase database,
  List<ResourceLanguage> languages,
) {
  return ResourceUnitOfWork.run(
    (uow) => uow.languages.replaceLanguagesFromManifest(languages),
  );
}

Future<void> _setInstallState(
  ResourceDatabase database,
  ResourceType resourceType,
  String id,
  InstallState installState,
) {
  return ResourceUnitOfWork.run(
    (uow) => uow.resources.setInstallState(resourceType, id, installState),
  );
}

Future<void> _waitFor(bool Function() condition) async {
  for (var i = 0; i < 200; i++) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  fail('Condition was not met in time');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await getIt.reset();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  tearDown(() async {
    await getIt.reset();
  });

  group('reads', () {
    test('queries resources by path with GLOB and depth', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      final queries = ResourceQueryService(database);
      await _replaceResources(database, ResourceType.audio, [
        _resource(
          id: 'OT/reader',
          type: ResourceType.audio,
          resourceName: 'OT reader',
          installable: false,
        ),
        _resource(
          id: 'OT/other',
          type: ResourceType.audio,
          resourceName: 'OT other',
          installable: false,
        ),
        _resource(
          id: 'NT/reader',
          type: ResourceType.audio,
          resourceName: 'NT reader',
          installable: false,
        ),
        _resource(
          id: 'OT/reader/Gen',
          type: ResourceType.audio,
          resourceName: 'Genesis',
        ),
      ]);

      final speakers = await queries.getResourcesByPath(ResourceType.audio, [
        PathMatcher.exact('OT'),
        PathMatcher.any(),
      ]);
      expect(speakers.map((r) => r.id).toSet(), {'OT/reader', 'OT/other'});

      await expectLater(
        queries.getResourcesByPath(ResourceType.audio, const []),
        throwsException,
      );
    });

    test('returns resource language directions and defaults to ltr', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      final queries = ResourceQueryService(database);
      await _replaceLanguages(database, [
        _language(
          'spa',
          'Spanish',
          textDirection: ResourceLanguageTextDirection.rtl,
        ),
      ]);
      await _replaceResources(database, ResourceType.gloss, [
        _resource(id: 'spa', langCode: 'spa'),
      ]);

      expect(
        (await queries.getLanguageForResource(
          ResourceType.gloss,
          'spa',
        ))?.textDirection,
        ResourceLanguageTextDirection.rtl,
      );
      expect(
        await queries.getLanguageForResource(ResourceType.gloss, 'unknown'),
        isNull,
      );
    });

    test('counts outdated resources by type', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      final queries = ResourceQueryService(database);
      await _replaceResources(database, ResourceType.gloss, [
        _resource(id: 'spa', serverUpdatedAt: 'v1'),
        _resource(id: 'fra', serverUpdatedAt: 'v1'),
      ]);
      await _replaceResources(database, ResourceType.bible, [
        _resource(id: 'eng', type: ResourceType.bible, serverUpdatedAt: 'v1'),
      ]);
      await _setInstallState(
        database,
        ResourceType.gloss,
        'spa',
        InstallState.installed,
      );
      await _setInstallState(
        database,
        ResourceType.bible,
        'eng',
        InstallState.installed,
      );

      var counts = await queries.getOutdatedResourceCounts();
      expect(counts.total, 0);

      await _replaceResources(database, ResourceType.gloss, [
        _resource(id: 'spa', serverUpdatedAt: 'v2'),
        _resource(id: 'fra', serverUpdatedAt: 'v1'),
      ]);

      counts = await queries.getOutdatedResourceCounts();
      expect(counts.total, 1);
      expect(counts.of(ResourceType.gloss), 1);
      expect(counts.of(ResourceType.bible), 0);

      await _setInstallState(
        database,
        ResourceType.gloss,
        'spa',
        InstallState.installed,
      );
      counts = await queries.getOutdatedResourceCounts();
      expect(counts.total, 0);
    });
  });

  group('watch streams', () {
    test('emits resource lists on writes', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      final queries = ResourceQueryService(database);
      final emissions = <List<Resource>>[];
      final subscription = queries
          .watchResourcesByType(ResourceType.gloss, includeRemoved: false)
          .listen(emissions.add);
      addTearDown(subscription.cancel);

      await _waitFor(() => emissions.isNotEmpty);
      expect(emissions.last, isEmpty);

      await _replaceResources(database, ResourceType.gloss, [
        _resource(id: 'spa'),
      ]);
      await _waitFor(() => emissions.last.length == 1);
      expect(emissions.last.single.id, 'spa');

      await _replaceResources(database, ResourceType.gloss, []);
      await _waitFor(() => emissions.last.isEmpty);
    });

    test('watches a single resource and ignores unrelated rows', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      final queries = ResourceQueryService(database);
      await _replaceResources(database, ResourceType.audio, [
        _resource(
          id: 'OT/RDB',
          type: ResourceType.audio,
          resourceName: 'Reader',
          installable: false,
        ),
      ]);

      final emissions = <Resource?>[];
      final subscription = queries
          .watchResource(ResourceType.audio, 'OT/RDB')
          .listen(emissions.add);
      addTearDown(subscription.cancel);

      await _waitFor(() => emissions.isNotEmpty);
      expect(emissions.last!.resourceName, 'Reader');

      await _replaceResources(database, ResourceType.audio, [
        _resource(
          id: 'OT/RDB',
          type: ResourceType.audio,
          resourceName: 'Reader',
          installable: false,
        ),
        _resource(
          id: 'OT/OTHER',
          type: ResourceType.audio,
          resourceName: 'Other',
          installable: false,
        ),
      ]);
      await _replaceResources(database, ResourceType.gloss, [
        _resource(id: 'spa'),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emissions, hasLength(1));

      await _replaceResources(database, ResourceType.audio, [
        _resource(
          id: 'OT/RDB',
          type: ResourceType.audio,
          resourceName: 'Reader Updated',
          installable: false,
        ),
      ]);
      await _waitFor(() => emissions.length == 2);
      expect(emissions.last!.resourceName, 'Reader Updated');
    });

    test('emits path matches on writes', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      final queries = ResourceQueryService(database);
      final emissions = <List<Resource>>[];
      final subscription = queries
          .watchResourcesByPath(ResourceType.audio, [
            PathMatcher.exact('OT'),
            PathMatcher.any(),
          ])
          .listen(emissions.add);
      addTearDown(subscription.cancel);

      await _waitFor(() => emissions.isNotEmpty);
      expect(emissions.last, isEmpty);

      await _replaceResources(database, ResourceType.audio, [
        _resource(
          id: 'OT/reader',
          type: ResourceType.audio,
          resourceName: 'Reader',
          installable: false,
        ),
        _resource(
          id: 'NT/reader',
          type: ResourceType.audio,
          resourceName: 'NT Reader',
          installable: false,
        ),
      ]);
      await _waitFor(() => emissions.last.length == 1);
      expect(emissions.last.single.id, 'OT/reader');

      await _replaceResources(database, ResourceType.audio, [
        _resource(
          id: 'OT/reader',
          type: ResourceType.audio,
          resourceName: 'Reader Updated',
          installable: false,
        ),
        _resource(
          id: 'NT/reader',
          type: ResourceType.audio,
          resourceName: 'NT Reader',
          installable: false,
        ),
      ]);
      await _waitFor(
        () => emissions.last.single.resourceName == 'Reader Updated',
      );
    });

    test('emits languages on writes', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      final queries = ResourceQueryService(database);
      final emissions = <List<ResourceLanguage>>[];
      final subscription = queries.watchLanguages().listen(emissions.add);
      addTearDown(subscription.cancel);

      await _waitFor(() => emissions.isNotEmpty);
      expect(emissions.last, isEmpty);

      await _replaceLanguages(database, [_language('spa', 'Spanish')]);
      await _waitFor(() => emissions.last.length == 1);
      expect(emissions.last.single.code, 'spa');

      await _replaceLanguages(database, []);
      await _waitFor(() => emissions.last.isEmpty);
    });

    test('emits outdated counts on writes', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      final queries = ResourceQueryService(database);
      final emissions = <OutdatedResourceCounts>[];
      final subscription = queries.watchOutdatedResourceCounts().listen(
        emissions.add,
      );
      addTearDown(subscription.cancel);

      await _waitFor(() => emissions.isNotEmpty);
      expect(emissions.last.total, 0);

      await _replaceResources(database, ResourceType.gloss, [
        _resource(id: 'spa', serverUpdatedAt: 'v1'),
      ]);
      await _setInstallState(
        database,
        ResourceType.gloss,
        'spa',
        InstallState.installed,
      );
      await _replaceResources(database, ResourceType.gloss, [
        _resource(id: 'spa', serverUpdatedAt: 'v2'),
      ]);
      await _waitFor(() => emissions.last.total == 1);
      expect(emissions.last.of(ResourceType.gloss), 1);

      await _setInstallState(
        database,
        ResourceType.gloss,
        'spa',
        InstallState.installed,
      );
      await _waitFor(() => emissions.last.total == 0);
    });
  });
}

ResourceDatabase _registerDatabase(ResourceDatabase database) {
  getIt.registerSingleton<ResourceDatabase>(database);
  addTearDown(database.close);
  return database;
}
