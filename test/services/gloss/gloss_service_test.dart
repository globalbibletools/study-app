import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/services/gloss/gloss_service.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fixtures/fake_resource_repository.dart';

class _FakeResourceService implements ResourceService {
  _FakeResourceService(this.dbPath);

  final String dbPath;
  bool installed = false;
  int acquireCalls = 0;
  Object? acquireError;

  @override
  Future<bool> resourceExists(ResourceType type, String id) async => installed;

  @override
  Future<String> getResourceLocalPath(ResourceType type, String id) async {
    if (!installed) throw ResourceMissingException(type, id);
    return dbPath;
  }

  @override
  Future<void> acquireResource(
    ResourceType type,
    String id, {
    bool respectDeclineCache = true,
  }) async {
    acquireCalls++;
    if (acquireError != null) throw acquireError!;
    installed = true;
  }

  @override
  void addResourceChangeListener(
    ResourceType type,
    void Function(ResourceType type, String id) listener,
  ) {}

  @override
  void removeResourceChangeListener(
    ResourceType type,
    void Function(ResourceType type, String id) listener,
  ) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late _FakeResourceService resourceService;
  late FakeResourceRepository resourceRepository;
  late GlossService glossService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('gloss_service_test_');
    final dbPath = p.join(tempDir.path, 'eng.db');
    final rawDb = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute(GlossSchema.createTextTable);
        await db.execute(GlossSchema.createVersesTable);
      },
    );
    await rawDb.insert(GlossSchema.textTable, {
      GlossSchema.textColId: 1,
      GlossSchema.textColText: 'created',
    });
    await rawDb.insert(GlossSchema.versesTable, {
      GlossSchema.versesColWordId: 'w1',
      GlossSchema.versesColText: 1,
      GlossSchema.versesColIsAi: 0,
    });
    await rawDb.close();

    await getIt.reset();
    final settings = SettingsRepository();
    await settings.init();
    await settings.glossLang.set('eng');
    resourceService = _FakeResourceService(dbPath);
    resourceRepository = FakeResourceRepository();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<ResourceRepository>(resourceRepository);
    glossService = GlossService();
  });

  tearDown(() async {
    await getIt.reset();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'acquires, reopens, and returns the gloss on a missing database',
    () async {
      final gloss = await glossService.glossForId(wordId: 'w1');

      expect(resourceService.acquireCalls, 1);
      expect(gloss?.gloss, 'created');
    },
  );

  test('acquire false returns null without acquiring', () async {
    final gloss = await glossService.glossForId(wordId: 'w1', acquire: false);

    expect(resourceService.acquireCalls, 0);
    expect(gloss, isNull);
  });

  test('returns null when acquisition fails', () async {
    resourceService.acquireError = const ResourceAcquisitionFailedException(
      ResourceType.gloss,
      'eng',
    );

    final gloss = await glossService.glossForId(wordId: 'w1');

    expect(resourceService.acquireCalls, 1);
    expect(gloss, isNull);
  });

  test('reads gloss text direction from the resource repository', () async {
    resourceRepository.language = ResourceLanguage(
      code: 'eng',
      name: 'English',
      textDirection: ResourceLanguageTextDirection.rtl,
    );

    final gloss = await glossService.glossForId(wordId: 'w1');

    expect(gloss?.textDirection, ResourceLanguageTextDirection.rtl);
  });
}
