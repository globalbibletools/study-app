import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/domains/resources/resource_database.dart';
import 'package:gbt/domains/resources/resource_language.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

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
  ResourceRepository repository,
  ResourceType resourceType,
  List<Resource> resources,
) {
  return repository.unitOfWork(
    (uow) => uow.replaceResourcesFromManifest(resourceType, resources),
  );
}

Future<void> _replaceLanguages(
  ResourceRepository repository,
  List<ResourceLanguage> languages,
) {
  return repository.unitOfWork(
    (uow) => uow.replaceLanguagesFromManifest(languages),
  );
}

Future<void> _setInstallState(
  ResourceRepository repository,
  ResourceType resourceType,
  String id,
  InstallState installState,
) {
  return repository.unitOfWork(
    (uow) => uow.setInstallState(resourceType, id, installState),
  );
}

Future<void> _waitFor(bool Function() condition) async {
  for (var i = 0; i < 200; i++) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  fail('Condition was not met in time');
}

const _oldResourceTable = '''
  create table resource (
    id text primary key,
    resource_type text not null,
    server_state text,
    install_state text,
    server_updated_at text,
    local_updated_at text,
    sha_256 text,
    size integer,
    url text,
    resource_name text not null,
    creator_name text,
    depth integer not null,
    lang_code text
  );
''';

const _oldLanguagesTable = '''
  create table languages (
    code text primary key,
    name text not null,
    text_direction text not null
  );
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('reads and manifest writes', () {
    test(
      'replaces resources and preserves install state and timestamps',
      () async {
        final repository = ResourceRepository.inMemory();

        await _replaceResources(repository, ResourceType.gloss, [
          _resource(
            id: 'spa',
            resourceName: 'Spanish',
            langCode: 'spa',
            serverUpdatedAt: 'v1',
          ),
          _resource(
            id: 'fra',
            resourceName: 'French',
            langCode: 'fra',
            serverUpdatedAt: 'v1',
          ),
          _resource(id: 'grp', resourceName: 'Group', installable: false),
        ]);
        await _setInstallState(
          repository,
          ResourceType.gloss,
          'spa',
          InstallState.installed,
        );

        await _replaceResources(repository, ResourceType.gloss, [
          _resource(
            id: 'spa',
            resourceName: 'Spanish Updated',
            langCode: 'spa',
            serverUpdatedAt: 'v2',
          ),
          _resource(
            id: 'deu',
            resourceName: 'German',
            langCode: 'deu',
            serverUpdatedAt: 'v2',
          ),
          _resource(id: 'grp', resourceName: 'Group', installable: false),
        ]);

        final all = await repository.getResourcesByType(ResourceType.gloss);
        expect(all.map((r) => r.id).toSet(), {'spa', 'fra', 'grp', 'deu'});

        final fra = await repository.getResource(ResourceType.gloss, 'fra');
        expect(fra!.installableDetails!.serverState, ServerState.removed);

        final active = await repository.getResourcesByType(
          ResourceType.gloss,
          includeRemoved: false,
        );
        expect(active.map((r) => r.id).toSet(), {'spa', 'grp', 'deu'});

        final spa = await repository.getResource(ResourceType.gloss, 'spa');
        expect(spa!.resourceName, 'Spanish Updated');
        expect(spa.installableDetails!.installState, InstallState.installed);
        expect(spa.installableDetails!.serverUpdatedAt, 'v2');
        expect(spa.installableDetails!.localUpdatedAt, 'v1');

        final spanish = await repository.getResourcesByType(
          ResourceType.gloss,
          langCode: 'spa',
        );
        expect(spanish.map((r) => r.id).toSet(), {'spa', 'grp'});

        final group = await repository.getResource(ResourceType.gloss, 'grp');
        expect(group!.installableDetails, isNull);
        expect(group.langCode, isNull);
      },
    );

    test('queries resources by path with GLOB and depth', () async {
      final repository = ResourceRepository.inMemory();
      await _replaceResources(repository, ResourceType.audio, [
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

      final speakers = await repository.getResourcesByPath(ResourceType.audio, [
        PathMatcher.exact('OT'),
        PathMatcher.any(),
      ]);
      expect(speakers.map((r) => r.id).toSet(), {'OT/reader', 'OT/other'});

      await expectLater(
        repository.getResourcesByPath(ResourceType.audio, const []),
        throwsException,
      );
    });

    test(
      'reads single resources, versions, install state, and languages',
      () async {
        final repository = ResourceRepository.inMemory();
        await _replaceLanguages(repository, [
          _language('spa', 'Spanish'),
          _language('fra', 'French'),
          _language(
            'ara',
            'Arabic',
            textDirection: ResourceLanguageTextDirection.rtl,
          ),
        ]);
        await _replaceResources(repository, ResourceType.bible, [
          _resource(
            id: 'eng',
            type: ResourceType.bible,
            resourceName: 'English',
            langCode: 'fra',
            serverUpdatedAt: 'v1',
          ),
        ]);

        expect((await repository.getLanguages()).map((l) => l.code), [
          'ara',
          'fra',
          'spa',
        ]);

        final resource = await repository.getResource(
          ResourceType.bible,
          'eng',
        );
        expect(resource!.resourceName, 'English');
        expect(resource.langCode, 'fra');
        expect(await repository.getResource(ResourceType.gloss, 'eng'), isNull);
        expect(
          await repository.getResource(ResourceType.bible, 'missing'),
          isNull,
        );

        final language = await repository.getLanguageForResource(
          ResourceType.bible,
          'eng',
        );
        expect(language!.code, 'fra');
        expect(
          await repository.getLanguageForResource(ResourceType.gloss, 'eng'),
          isNull,
        );

        expect(
          await repository.isInstalled(ResourceType.bible, 'eng'),
          isFalse,
        );
        await _setInstallState(
          repository,
          ResourceType.bible,
          'eng',
          InstallState.installed,
        );
        expect(await repository.isInstalled(ResourceType.bible, 'eng'), isTrue);
        expect(
          await repository.getResourceVersion(ResourceType.bible, 'eng'),
          'v1',
        );
        expect(
          await repository.getResourceVersion(ResourceType.bible, 'missing'),
          isNull,
        );

        await _setInstallState(
          repository,
          ResourceType.bible,
          'eng',
          InstallState.notInstalled,
        );
        expect(
          await repository.isInstalled(ResourceType.bible, 'eng'),
          isFalse,
        );
      },
    );

    test('setInstallState filters by resource type', () async {
      final repository = ResourceRepository.inMemory();
      await _replaceResources(repository, ResourceType.gloss, [
        _resource(id: 'spa'),
      ]);

      await _setInstallState(
        repository,
        ResourceType.bible,
        'spa',
        InstallState.installed,
      );

      expect(await repository.isInstalled(ResourceType.gloss, 'spa'), isFalse);
      final resource = await repository.getResource(ResourceType.gloss, 'spa');
      expect(resource!.installableDetails!.localUpdatedAt, isNull);
    });

    test('replaces languages preserving existing rows until removed', () async {
      final repository = ResourceRepository.inMemory();
      await _replaceLanguages(repository, [
        _language('spa', 'Spanish'),
        _language('fra', 'French'),
      ]);

      await _replaceLanguages(repository, [
        _language(
          'spa',
          'Español',
          textDirection: ResourceLanguageTextDirection.rtl,
        ),
        _language('deu', 'German'),
      ]);

      final languages = await repository.getLanguages();
      expect(languages.map((l) => l.code).toSet(), {'spa', 'deu'});
      final spanish = languages.singleWhere((l) => l.code == 'spa');
      expect(spanish.name, 'Español');
      expect(spanish.textDirection, ResourceLanguageTextDirection.rtl);

      await _replaceLanguages(repository, []);
      expect(await repository.getLanguages(), isEmpty);
    });

    test('counts outdated resources by type', () async {
      final repository = ResourceRepository.inMemory();
      await _replaceResources(repository, ResourceType.gloss, [
        _resource(id: 'spa', serverUpdatedAt: 'v1'),
        _resource(id: 'fra', serverUpdatedAt: 'v1'),
      ]);
      await _replaceResources(repository, ResourceType.bible, [
        _resource(id: 'eng', type: ResourceType.bible, serverUpdatedAt: 'v1'),
      ]);
      await _setInstallState(
        repository,
        ResourceType.gloss,
        'spa',
        InstallState.installed,
      );
      await _setInstallState(
        repository,
        ResourceType.bible,
        'eng',
        InstallState.installed,
      );

      var counts = await repository.getOutdatedResourceCounts();
      expect(counts.total, 0);

      await _replaceResources(repository, ResourceType.gloss, [
        _resource(id: 'spa', serverUpdatedAt: 'v2'),
        _resource(id: 'fra', serverUpdatedAt: 'v1'),
      ]);

      counts = await repository.getOutdatedResourceCounts();
      expect(counts.total, 1);
      expect(counts.of(ResourceType.gloss), 1);
      expect(counts.of(ResourceType.bible), 0);

      await _setInstallState(
        repository,
        ResourceType.gloss,
        'spa',
        InstallState.installed,
      );
      counts = await repository.getOutdatedResourceCounts();
      expect(counts.total, 0);
    });

    test('maps unexpected enum values to the existing fallbacks', () async {
      final database = ResourceDatabase.inMemory();
      addTearDown(database.close);
      final repository = ResourceRepository.withDatabase(database);

      await database.customStatement('''
        insert into resource (
          id, resource_type, server_state, install_state, server_updated_at,
          local_updated_at, sha_256, size, url, resource_name, creator_name,
          depth, lang_code
        ) values (
          'spa', 'gloss', 'weird', 'weird', 'v1', 'v1', 'sha', 1, 'url',
          'Spanish', null, 0, 'spa'
        );
      ''');
      await database.customStatement('''
        insert into languages (code, name, text_direction)
        values ('spa', 'Spanish', 'weird');
      ''');

      final resource = await repository.getResource(ResourceType.gloss, 'spa');
      expect(resource!.installableDetails!.serverState, ServerState.removed);
      expect(
        resource.installableDetails!.installState,
        InstallState.notInstalled,
      );

      final language = await repository.getLanguageForResource(
        ResourceType.gloss,
        'spa',
      );
      expect(language!.textDirection, ResourceLanguageTextDirection.ltr);
    });
  });

  group('watch streams', () {
    test('emits resource lists on changes', () async {
      final repository = ResourceRepository.inMemory();
      final emissions = <List<Resource>>[];
      final subscription = repository
          .watchResourcesByType(ResourceType.gloss, includeRemoved: false)
          .listen(emissions.add);
      addTearDown(subscription.cancel);

      await _waitFor(() => emissions.isNotEmpty);
      expect(emissions.last, isEmpty);

      await _replaceResources(repository, ResourceType.gloss, [
        _resource(id: 'spa'),
      ]);
      await _waitFor(() => emissions.last.length == 1);
      expect(emissions.last.single.id, 'spa');

      await _replaceResources(repository, ResourceType.gloss, []);
      await _waitFor(() => emissions.last.isEmpty);
    });

    test('watches a single resource and ignores unrelated rows', () async {
      final repository = ResourceRepository.inMemory();
      await _replaceResources(repository, ResourceType.audio, [
        _resource(
          id: 'OT/RDB',
          type: ResourceType.audio,
          resourceName: 'Reader',
          installable: false,
        ),
      ]);

      final emissions = <Resource?>[];
      final subscription = repository
          .watchResource(ResourceType.audio, 'OT/RDB')
          .listen(emissions.add);
      addTearDown(subscription.cancel);

      await _waitFor(() => emissions.isNotEmpty);
      expect(emissions.last!.resourceName, 'Reader');

      await _replaceResources(repository, ResourceType.audio, [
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
      await _replaceResources(repository, ResourceType.gloss, [
        _resource(id: 'spa'),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emissions, hasLength(1));

      await _replaceResources(repository, ResourceType.audio, [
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

    test('watches resources by path', () async {
      final repository = ResourceRepository.inMemory();
      await _replaceResources(repository, ResourceType.audio, [
        _resource(
          id: 'OT/RDB',
          type: ResourceType.audio,
          resourceName: 'Reader',
          installable: false,
        ),
        _resource(
          id: 'OT/RDB/Gen',
          type: ResourceType.audio,
          resourceName: 'Genesis',
        ),
      ]);

      final emissions = <List<Resource>>[];
      final subscription = repository
          .watchResourcesByPath(ResourceType.audio, [
            PathMatcher.exact('OT'),
            PathMatcher.any(),
          ])
          .listen(emissions.add);
      addTearDown(subscription.cancel);

      await _waitFor(() => emissions.isNotEmpty);
      expect(emissions.last.map((r) => r.id), ['OT/RDB']);

      await _replaceResources(repository, ResourceType.audio, [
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
        _resource(
          id: 'OT/RDB/Gen',
          type: ResourceType.audio,
          resourceName: 'Genesis',
        ),
      ]);
      await _waitFor(() => emissions.last.length == 2);
      expect(emissions.last.map((r) => r.id).toSet(), {'OT/RDB', 'OT/OTHER'});

      expect(
        () => repository.watchResourcesByPath(ResourceType.audio, const []),
        throwsException,
      );
    });

    test('emits languages on changes', () async {
      final repository = ResourceRepository.inMemory();
      final emissions = <List<ResourceLanguage>>[];
      final subscription = repository.watchLanguages().listen(emissions.add);
      addTearDown(subscription.cancel);

      await _waitFor(() => emissions.isNotEmpty);
      expect(emissions.last, isEmpty);

      await _replaceLanguages(repository, [_language('spa', 'Spanish')]);
      await _waitFor(() => emissions.last.length == 1);
      expect(emissions.last.single.code, 'spa');

      await _replaceLanguages(repository, []);
      await _waitFor(() => emissions.last.isEmpty);
    });

    test('emits outdated counts on changes', () async {
      final repository = ResourceRepository.inMemory();
      final emissions = <OutdatedResourceCounts>[];
      final subscription = repository.watchOutdatedResourceCounts().listen(
        emissions.add,
      );
      addTearDown(subscription.cancel);

      await _waitFor(() => emissions.isNotEmpty);
      expect(emissions.last.total, 0);

      await _replaceResources(repository, ResourceType.gloss, [
        _resource(id: 'spa', serverUpdatedAt: 'v1'),
      ]);
      await _setInstallState(
        repository,
        ResourceType.gloss,
        'spa',
        InstallState.installed,
      );
      await _replaceResources(repository, ResourceType.gloss, [
        _resource(id: 'spa', serverUpdatedAt: 'v2'),
      ]);
      await _waitFor(() => emissions.last.total == 1);
      expect(emissions.last.of(ResourceType.gloss), 1);

      await _setInstallState(
        repository,
        ResourceType.gloss,
        'spa',
        InstallState.installed,
      );
      await _waitFor(() => emissions.last.total == 0);
    });
  });

  group('unit of work', () {
    test('commits writes after the closure returns', () async {
      final repository = ResourceRepository.inMemory();
      await repository.unitOfWork((uow) async {
        await uow.replaceResourcesFromManifest(ResourceType.gloss, [
          _resource(id: 'spa'),
        ]);
        await uow.setInstallState(
          ResourceType.gloss,
          'spa',
          InstallState.installed,
        );
      });

      final resource = await repository.getResource(ResourceType.gloss, 'spa');
      expect(resource, isNotNull);
      expect(await repository.isInstalled(ResourceType.gloss, 'spa'), isTrue);
    });

    test('rolls back writes when the closure throws', () async {
      final repository = ResourceRepository.inMemory();
      await _replaceResources(repository, ResourceType.gloss, [
        _resource(id: 'spa'),
      ]);

      await expectLater(
        repository.unitOfWork((uow) async {
          await uow.setInstallState(
            ResourceType.gloss,
            'spa',
            InstallState.installed,
          );
          await uow.replaceResourcesFromManifest(ResourceType.gloss, [
            _resource(id: 'fra'),
          ]);
          throw Exception('rollback');
        }),
        throwsException,
      );

      expect(await repository.isInstalled(ResourceType.gloss, 'spa'), isFalse);
      expect(await repository.getResource(ResourceType.gloss, 'fra'), isNull);
    });

    test('reads inside the closure see uncommitted writes', () async {
      final repository = ResourceRepository.inMemory();

      await repository.unitOfWork((uow) async {
        await uow.replaceResourcesFromManifest(ResourceType.gloss, [
          _resource(id: 'spa'),
        ]);

        final resource = await uow.getResource(ResourceType.gloss, 'spa');
        expect(resource, isNotNull);
        expect(await uow.getResourcesByType(ResourceType.gloss), [
          isA<Resource>().having((r) => r.id, 'id', 'spa'),
        ]);
      });
    });

    test('root repository does not expose write methods', () {
      final repository = ResourceRepository.inMemory();
      final dynamic root = repository;

      expect(
        () => root.setInstallState(
          ResourceType.gloss,
          'spa',
          InstallState.installed,
        ),
        throwsNoSuchMethodError,
      );
      expect(
        () =>
            root.replaceResourcesFromManifest(ResourceType.gloss, <Resource>[]),
        throwsNoSuchMethodError,
      );
      expect(
        () => root.replaceLanguagesFromManifest(<ResourceLanguage>[]),
        throwsNoSuchMethodError,
      );
    });

    test('rejects writes after the closure returns', () async {
      final repository = ResourceRepository.inMemory();
      await _replaceResources(repository, ResourceType.gloss, [
        _resource(id: 'spa'),
      ]);

      late ResourceUnitOfWorkRepository unitOfWork;
      await repository.unitOfWork((uow) async {
        unitOfWork = uow;
      });

      await expectLater(
        unitOfWork.setInstallState(
          ResourceType.gloss,
          'spa',
          InstallState.installed,
        ),
        throwsStateError,
      );
      await expectLater(
        unitOfWork.replaceResourcesFromManifest(ResourceType.gloss, []),
        throwsStateError,
      );
      await expectLater(
        unitOfWork.replaceLanguagesFromManifest([]),
        throwsStateError,
      );

      expect(await repository.isInstalled(ResourceType.gloss, 'spa'), isFalse);
      expect(
        await repository.getResource(ResourceType.gloss, 'spa'),
        isNotNull,
      );
    });

    test('rejects nested units of work', () async {
      final repository = ResourceRepository.inMemory();

      await expectLater(
        repository.unitOfWork((uow) => repository.unitOfWork((_) async {})),
        throwsStateError,
      );
    });
  });

  group('legacy database compatibility', () {
    test('retains existing v2 catalog and install state', () async {
      final tempDir = await Directory.systemTemp.createTemp('resource_repo_');
      addTearDown(() => tempDir.delete(recursive: true));
      final file = File(p.join(tempDir.path, 'resources.db'));
      final old = sqlite.sqlite3.open(file.path);
      old.execute(_oldLanguagesTable);
      old.execute(_oldResourceTable);
      old.execute('''
        insert into languages (code, name, text_direction)
        values ('spa', 'Spanish', 'ltr');
      ''');
      old.execute('''
        insert into resource (
          id, resource_type, server_state, install_state, server_updated_at,
          local_updated_at, sha_256, size, url, resource_name, creator_name,
          depth, lang_code
        ) values (
          'spa', 'gloss', 'available', 'installed', 'v1', 'v1', 'sha', 100,
          'https://example.com/spa', 'Spanish Glosses', null, 0, 'spa'
        );
      ''');
      old.execute('pragma user_version = 2;');
      old.close();

      final database = ResourceDatabase(NativeDatabase(file));
      addTearDown(database.close);
      final repository = ResourceRepository.withDatabase(database);

      final resource = await repository.getResource(ResourceType.gloss, 'spa');
      expect(resource!.resourceName, 'Spanish Glosses');
      expect(resource.installableDetails!.installState, InstallState.installed);
      expect(resource.langCode, 'spa');
      expect(await repository.isInstalled(ResourceType.gloss, 'spa'), isTrue);
      expect(
        (await repository.getLanguageForResource(
          ResourceType.gloss,
          'spa',
        ))?.name,
        'Spanish',
      );

      final columns = await database
          .customSelect("pragma table_info('resource')")
          .get();
      expect(columns.map((row) => row.read<String>('name')), [
        'id',
        'resource_type',
        'server_state',
        'install_state',
        'server_updated_at',
        'local_updated_at',
        'sha_256',
        'size',
        'url',
        'resource_name',
        'creator_name',
        'depth',
        'lang_code',
      ]);
    });

    test('upgrades an existing v1 database to v2', () async {
      final tempDir = await Directory.systemTemp.createTemp('resource_repo_');
      addTearDown(() => tempDir.delete(recursive: true));
      final file = File(p.join(tempDir.path, 'resources.db'));
      final old = sqlite.sqlite3.open(file.path);
      old.execute('''
        create table resource (
          id text primary key,
          resource_type text not null,
          server_state text,
          install_state text,
          server_updated_at text,
          local_updated_at text,
          sha_256 text,
          size integer,
          url text,
          resource_name text not null,
          creator_name text,
          depth integer not null
        );
      ''');
      old.execute('''
        insert into resource (
          id, resource_type, server_state, install_state, server_updated_at,
          local_updated_at, sha_256, size, url, resource_name, creator_name,
          depth
        ) values (
          'spa', 'gloss', 'available', 'installed', 'v1', 'v1', 'sha', 100,
          'https://example.com/spa', 'Spanish Glosses', null, 0
        );
      ''');
      old.execute('pragma user_version = 1;');
      old.close();

      final database = ResourceDatabase(NativeDatabase(file));
      addTearDown(database.close);
      final repository = ResourceRepository.withDatabase(database);

      final resource = await repository.getResource(ResourceType.gloss, 'spa');
      expect(resource!.langCode, isNull);
      expect(resource.installableDetails!.installState, InstallState.installed);
      expect(await repository.getLanguages(), isEmpty);
    });

    test('production database opens resources.db in documents', () async {
      final tempDir = await Directory.systemTemp.createTemp('resource_repo_');
      addTearDown(() => tempDir.delete(recursive: true));

      var pathProviderCalls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async {
              pathProviderCalls++;
              if (call.method == 'getApplicationDocumentsDirectory' ||
                  call.method == 'getTemporaryDirectory') {
                return tempDir.path;
              }
              return null;
            },
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/path_provider'),
              null,
            ),
      );

      final file = File(p.join(tempDir.path, 'resources.db'));
      final old = sqlite.sqlite3.open(file.path);
      old.execute(_oldLanguagesTable);
      old.execute(_oldResourceTable);
      old.execute('''
        insert into resource (
          id, resource_type, server_state, install_state, server_updated_at,
          local_updated_at, sha_256, size, url, resource_name, creator_name,
          depth, lang_code
        ) values (
          'spa', 'gloss', 'available', 'installed', 'v1', 'v1', 'sha', 100,
          'https://example.com/spa', 'Spanish Glosses', null, 0, 'spa'
        );
      ''');
      old.execute('pragma user_version = 2;');
      old.close();

      final database = ResourceDatabase.open();
      addTearDown(database.close);
      final repository = ResourceRepository.withDatabase(database);
      await Future<void>.delayed(Duration.zero);
      expect(pathProviderCalls, 0);

      final resource = await repository.getResource(ResourceType.gloss, 'spa');
      expect(pathProviderCalls, greaterThan(0));
      expect(resource!.resourceName, 'Spanish Glosses');
      expect(resource.installableDetails!.installState, InstallState.installed);
    });
  });
}
