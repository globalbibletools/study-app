import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/domains/resources/resource_database.dart';
import 'package:gbt/domains/resources/resource_language.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/resources/resource_unit_of_work.dart';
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
  ResourceDatabase database,
  ResourceType resourceType,
  List<Resource> resources,
) {
  return database.unitOfWork(
    (uow) =>
        uow.resources.replaceResourcesFromManifest(resourceType, resources),
  );
}

Future<void> _replaceLanguages(
  ResourceDatabase database,
  List<ResourceLanguage> languages,
) {
  return database.unitOfWork(
    (uow) => uow.languages.replaceLanguagesFromManifest(languages),
  );
}

Future<void> _setInstallState(
  ResourceDatabase database,
  ResourceType resourceType,
  String id,
  InstallState installState,
) {
  return database.unitOfWork(
    (uow) => uow.resources.setInstallState(resourceType, id, installState),
  );
}

ResourceQueryService _queries(ResourceDatabase database) =>
    ResourceQueryService(database);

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

  setUp(() async {
    await getIt.reset();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  tearDown(() async {
    await getIt.reset();
  });

  group('writes and service reads', () {
    test(
      'replaces resources and preserves install state and timestamps',
      () async {
        final database = _registerDatabase(ResourceDatabase.inMemory());
        final queries = _queries(database);

        await _replaceResources(database, ResourceType.gloss, [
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
          database,
          ResourceType.gloss,
          'spa',
          InstallState.installed,
        );

        await _replaceResources(database, ResourceType.gloss, [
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

        final all = await queries.getResourcesByType(ResourceType.gloss);
        expect(all.map((r) => r.id).toSet(), {'spa', 'fra', 'grp', 'deu'});

        final fra = await queries.getResource(ResourceType.gloss, 'fra');
        expect(fra!.installableDetails!.serverState, ServerState.removed);

        final active = await queries.getResourcesByType(
          ResourceType.gloss,
          includeRemoved: false,
        );
        expect(active.map((r) => r.id).toSet(), {'spa', 'grp', 'deu'});

        final spa = await database.unitOfWork(
          (uow) => uow.resources.getResource(ResourceType.gloss, 'spa'),
        );
        expect(spa!.resourceName, 'Spanish Updated');
        expect(spa.installableDetails!.installState, InstallState.installed);
        expect(spa.installableDetails!.serverUpdatedAt, 'v2');
        expect(spa.installableDetails!.localUpdatedAt, 'v1');

        final spanish = await queries.getResourcesByType(
          ResourceType.gloss,
          langCode: 'spa',
        );
        expect(spanish.map((r) => r.id).toSet(), {'spa', 'grp'});

        final group = await queries.getResource(ResourceType.gloss, 'grp');
        expect(group!.installableDetails, isNull);
        expect(group.langCode, isNull);
      },
    );

    test(
      'reads single resources, versions, install state, and languages',
      () async {
        final database = _registerDatabase(ResourceDatabase.inMemory());
        final queries = _queries(database);

        await _replaceLanguages(database, [
          _language('spa', 'Spanish'),
          _language('fra', 'French'),
          _language(
            'ara',
            'Arabic',
            textDirection: ResourceLanguageTextDirection.rtl,
          ),
        ]);
        await _replaceResources(database, ResourceType.bible, [
          _resource(
            id: 'eng',
            type: ResourceType.bible,
            resourceName: 'English',
            langCode: 'fra',
            serverUpdatedAt: 'v1',
          ),
        ]);

        expect((await queries.getLanguages()).map((l) => l.code), [
          'ara',
          'fra',
          'spa',
        ]);

        final resource = await queries.getResource(ResourceType.bible, 'eng');
        expect(resource!.resourceName, 'English');
        expect(resource.langCode, 'fra');
        expect(await queries.getResource(ResourceType.gloss, 'eng'), isNull);
        expect(
          await queries.getResource(ResourceType.bible, 'missing'),
          isNull,
        );

        final language = await queries.getLanguageForResource(
          ResourceType.bible,
          'eng',
        );
        expect(language!.code, 'fra');
        expect(
          await queries.getLanguageForResource(ResourceType.gloss, 'eng'),
          isNull,
        );

        expect(
          await database.unitOfWork(
            (uow) => uow.resources.isInstalled(ResourceType.bible, 'eng'),
          ),
          isFalse,
        );
        await _setInstallState(
          database,
          ResourceType.bible,
          'eng',
          InstallState.installed,
        );
        expect(
          await database.unitOfWork(
            (uow) => uow.resources.isInstalled(ResourceType.bible, 'eng'),
          ),
          isTrue,
        );
        expect(
          await database.unitOfWork(
            (uow) =>
                uow.resources.getResourceVersion(ResourceType.bible, 'eng'),
          ),
          'v1',
        );
        expect(
          await database.unitOfWork(
            (uow) =>
                uow.resources.getResourceVersion(ResourceType.bible, 'missing'),
          ),
          isNull,
        );

        await _setInstallState(
          database,
          ResourceType.bible,
          'eng',
          InstallState.notInstalled,
        );
        expect(
          await database.unitOfWork(
            (uow) => uow.resources.isInstalled(ResourceType.bible, 'eng'),
          ),
          isFalse,
        );
      },
    );

    test('setInstallState filters by resource type', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      final queries = _queries(database);
      await _replaceResources(database, ResourceType.gloss, [
        _resource(id: 'spa'),
      ]);

      await _setInstallState(
        database,
        ResourceType.bible,
        'spa',
        InstallState.installed,
      );

      expect(
        await database.unitOfWork(
          (uow) => uow.resources.isInstalled(ResourceType.gloss, 'spa'),
        ),
        isFalse,
      );
      final resource = await queries.getResource(ResourceType.gloss, 'spa');
      expect(resource!.installableDetails!.localUpdatedAt, isNull);
    });

    test('replaces languages preserving existing rows until removed', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      final queries = _queries(database);
      await _replaceLanguages(database, [
        _language('spa', 'Spanish'),
        _language('fra', 'French'),
      ]);

      await _replaceLanguages(database, [
        _language(
          'spa',
          'Español',
          textDirection: ResourceLanguageTextDirection.rtl,
        ),
        _language('deu', 'German'),
      ]);

      final languages = await queries.getLanguages();
      expect(languages.map((l) => l.code).toSet(), {'spa', 'deu'});
      final spanish = languages.singleWhere((l) => l.code == 'spa');
      expect(spanish.name, 'Español');
      expect(spanish.textDirection, ResourceLanguageTextDirection.rtl);

      await _replaceLanguages(database, []);
      expect(await queries.getLanguages(), isEmpty);
    });

    test('maps unexpected enum values to the existing fallbacks', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      final queries = _queries(database);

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

      final resource = await queries.getResource(ResourceType.gloss, 'spa');
      expect(resource!.installableDetails!.serverState, ServerState.removed);
      expect(
        resource.installableDetails!.installState,
        InstallState.notInstalled,
      );

      final language = await queries.getLanguageForResource(
        ResourceType.gloss,
        'spa',
      );
      expect(language!.textDirection, ResourceLanguageTextDirection.ltr);
    });
  });

  group('unit of work', () {
    test('commits writes after the closure returns', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      await database.unitOfWork((uow) async {
        await uow.resources.replaceResourcesFromManifest(ResourceType.gloss, [
          _resource(id: 'spa'),
        ]);
        await uow.resources.setInstallState(
          ResourceType.gloss,
          'spa',
          InstallState.installed,
        );
      });

      final resource = await database.unitOfWork(
        (uow) => uow.resources.getResource(ResourceType.gloss, 'spa'),
      );
      expect(resource, isNotNull);
      expect(
        await database.unitOfWork(
          (uow) => uow.resources.isInstalled(ResourceType.gloss, 'spa'),
        ),
        isTrue,
      );
    });

    test('rolls back writes when the closure throws', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      await _replaceResources(database, ResourceType.gloss, [
        _resource(id: 'spa'),
      ]);

      await expectLater(
        database.unitOfWork((uow) async {
          await uow.resources.setInstallState(
            ResourceType.gloss,
            'spa',
            InstallState.installed,
          );
          await uow.resources.replaceResourcesFromManifest(ResourceType.gloss, [
            _resource(id: 'fra'),
          ]);
          throw Exception('rollback');
        }),
        throwsException,
      );

      expect(
        await database.unitOfWork(
          (uow) => uow.resources.isInstalled(ResourceType.gloss, 'spa'),
        ),
        isFalse,
      );
      expect(
        await database.unitOfWork(
          (uow) => uow.resources.getResource(ResourceType.gloss, 'fra'),
        ),
        isNull,
      );
    });

    test('reads inside the closure see uncommitted writes', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());

      await database.unitOfWork((uow) async {
        await uow.resources.replaceResourcesFromManifest(ResourceType.gloss, [
          _resource(id: 'spa'),
        ]);

        final resource = await uow.resources.getResource(
          ResourceType.gloss,
          'spa',
        );
        expect(resource, isNotNull);
        expect(
          await uow.resources.isInstalled(ResourceType.gloss, 'spa'),
          isFalse,
        );
      });
    });

    test('rejects repository access after the closure returns', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());
      await _replaceResources(database, ResourceType.gloss, [
        _resource(id: 'spa'),
      ]);

      final ResourceUnitOfWork unitOfWork = await _retainUnitOfWork(database);

      await expectLater(
        unitOfWork.resources.setInstallState(
          ResourceType.gloss,
          'spa',
          InstallState.installed,
        ),
        throwsStateError,
      );
      await expectLater(
        unitOfWork.resources.replaceResourcesFromManifest(
          ResourceType.gloss,
          [],
        ),
        throwsStateError,
      );
      await expectLater(
        unitOfWork.resources.getResource(ResourceType.gloss, 'spa'),
        throwsStateError,
      );
      await expectLater(
        unitOfWork.languages.replaceLanguagesFromManifest([]),
        throwsStateError,
      );

      expect(
        await database.unitOfWork(
          (uow) => uow.resources.isInstalled(ResourceType.gloss, 'spa'),
        ),
        isFalse,
      );
      expect(
        await database.unitOfWork(
          (uow) => uow.resources.getResource(ResourceType.gloss, 'spa'),
        ),
        isNotNull,
      );
    });

    test('rejects nested units of work', () async {
      final database = _registerDatabase(ResourceDatabase.inMemory());

      await expectLater(
        database.unitOfWork((_) => database.unitOfWork((_) async {})),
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

      final database = _registerDatabase(
        ResourceDatabase(NativeDatabase(file)),
      );
      final queries = _queries(database);

      final resource = await queries.getResource(ResourceType.gloss, 'spa');
      expect(resource!.resourceName, 'Spanish Glosses');
      expect(resource.installableDetails!.installState, InstallState.installed);
      expect(resource.langCode, 'spa');
      expect(
        await database.unitOfWork(
          (uow) => uow.resources.isInstalled(ResourceType.gloss, 'spa'),
        ),
        isTrue,
      );
      expect(
        (await queries.getLanguageForResource(ResourceType.gloss, 'spa'))?.name,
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

      final database = _registerDatabase(
        ResourceDatabase(NativeDatabase(file)),
      );
      final queries = _queries(database);

      final resource = await queries.getResource(ResourceType.gloss, 'spa');
      expect(resource!.langCode, isNull);
      expect(resource.installableDetails!.installState, InstallState.installed);
      expect(await queries.getLanguages(), isEmpty);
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

      final database = _registerDatabase(ResourceDatabase.open());
      final queries = _queries(database);
      await Future<void>.delayed(Duration.zero);
      expect(pathProviderCalls, 0);

      final resource = await queries.getResource(ResourceType.gloss, 'spa');
      expect(pathProviderCalls, greaterThan(0));
      expect(resource!.resourceName, 'Spanish Glosses');
      expect(resource.installableDetails!.installState, InstallState.installed);
    });
  });
}

Future<ResourceUnitOfWork> _retainUnitOfWork(ResourceDatabase database) async {
  late ResourceUnitOfWork retained;
  await database.unitOfWork((uow) async {
    retained = uow;
  });
  return retained;
}

ResourceDatabase _registerDatabase(ResourceDatabase database) {
  getIt.registerSingleton<ResourceDatabase>(database);
  addTearDown(database.close);
  return database;
}
