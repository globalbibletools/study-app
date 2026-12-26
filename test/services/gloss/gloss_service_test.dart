import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/services/gloss/gloss_service.dart';
import 'package:gbt/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeResourceService implements ResourceService {
  _FakeResourceService(this.dbPath);

  final String dbPath;
  bool installed = false;
  int acquireCalls = 0;
  Object? acquireError;
  final List<({ResourceHandle handle, ResourceHandleCallback onChange})>
  handles = [];

  @override
  Future<bool> resourceExists(ResourceType type, String id) async => installed;

  @override
  Future<String> getResourceLocalPath(ResourceType type, String id) async {
    if (!installed) throw ResourceMissingException(type, id);
    return dbPath;
  }

  @override
  Future<ResourceHandle> getResourceHandle(
    ResourceType type,
    String id, {
    required ResourceHandleCallback onChange,
  }) async {
    if (!installed) throw ResourceMissingException(type, id);
    late final ResourceHandle handle;
    handle = ResourceHandle(
      path: dbPath,
      close: () => handles.removeWhere(
        (registered) => identical(registered.handle, handle),
      ),
    );
    handles.add((handle: handle, onChange: onChange));
    return handle;
  }

  @override
  Future<ResourceLanguage?> getLanguageForResource(
    ResourceType type,
    String id,
  ) async => null;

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
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<ResourceService>(resourceService);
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

  test('registers its open database and closes on replace', () async {
    resourceService.installed = true;
    final gloss = await glossService.glossForId(wordId: 'w1');
    expect(gloss?.gloss, 'created');
    expect(resourceService.handles, hasLength(1));

    final registered = resourceService.handles.single;
    await registered.onChange(registered.handle, ResourceHandleAction.replace);

    expect(resourceService.handles, isEmpty);
    final reopened = await glossService.glossForId(wordId: 'w1');
    expect(reopened?.gloss, 'created');
    expect(resourceService.handles, hasLength(1));
  });
}
