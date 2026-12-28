import 'dart:async';
import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
// ignore: implementation_imports
import 'package:sqflite/src/sqflite_import.dart'
    show SqfliteDatabaseFactoryBase;

import '../../fixtures/fake_resource_repository.dart';

class _FakeResourceService implements ResourceService {
  final Map<String, String> paths = {};
  final List<
    ({
      ResourceType type,
      String id,
      ResourceHandle handle,
      ResourceHandleCallback onChange,
    })
  >
  resourceHandles = [];
  int pathCalls = 0;
  int acquireCalls = 0;
  int listenerCalls = 0;
  Completer<void>? pathGate;

  @override
  Future<ResourceHandle> getResourceHandle(
    ResourceType type,
    String id, {
    required ResourceHandleCallback onChange,
  }) async {
    pathCalls++;
    final path = paths[id];
    if (path == null) throw ResourceMissingException(type, id);
    late final ResourceHandle handle;
    handle = ResourceHandle(
      path: path,
      close: () => resourceHandles.removeWhere(
        (registered) =>
            registered.type == type &&
            registered.id == id &&
            identical(registered.handle, handle),
      ),
    );
    resourceHandles.add((
      type: type,
      id: id,
      handle: handle,
      onChange: onChange,
    ));
    if (pathGate != null) await pathGate!.future;
    return handle;
  }

  Future<void> releaseHandles(ResourceType type, String id) async {
    final snapshot = resourceHandles
        .where((registered) => registered.type == type && registered.id == id)
        .toList();
    for (final registered in snapshot) {
      await registered.onChange(registered.handle);
    }
  }

  int activeHandles(ResourceType type, String id) => resourceHandles
      .where((registered) => registered.type == type && registered.id == id)
      .length;

  @override
  Future<bool> resourceExists(ResourceType type, String id) async =>
      paths.containsKey(id);

  @override
  Future<void> acquireResource(
    ResourceType type,
    String id, {
    bool respectDeclineCache = true,
  }) async {
    acquireCalls++;
  }

  @override
  void addResourceChangeListener(
    ResourceType type,
    void Function(ResourceType type, String id) listener,
  ) {
    listenerCalls++;
  }

  @override
  void removeResourceChangeListener(
    ResourceType type,
    void Function(ResourceType type, String id) listener,
  ) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _createGlossDatabase(
  String path, {
  required List<Map<String, Object?>> textRows,
  required List<Map<String, Object?>> verseRows,
}) async {
  final db = await openDatabase(
    path,
    version: 1,
    onCreate: (db, version) async {
      await db.execute(GlossSchema.createTextTable);
      await db.execute(GlossSchema.createVersesTable);
      for (final row in textRows) {
        await db.insert(GlossSchema.textTable, row);
      }
      for (final row in verseRows) {
        await db.insert(GlossSchema.versesTable, row);
      }
    },
  );
  await db.close();
}

class _QueryFailingFactory extends SqfliteDatabaseFactoryBase {
  _QueryFailingFactory(this._inner, this._onRawQuery, this._onOpen);

  final DatabaseFactory _inner;
  final Future<void> Function(Database database) _onRawQuery;
  final void Function() _onOpen;
  final List<_QueryFailingDatabase> databases = [];

  @override
  Future<Database> openDatabase(
    String path, {
    OpenDatabaseOptions? options,
  }) async {
    _onOpen();
    final database = await _inner.openDatabase(path, options: options);
    final wrapped = _QueryFailingDatabase(database, _onRawQuery);
    databases.add(wrapped);
    return wrapped;
  }

  @override
  Future<T> invokeMethod<T>(String method, [Object? arguments]) =>
      throw UnimplementedError();
}

class _QueryFailingDatabase implements Database {
  _QueryFailingDatabase(this._inner, this._onRawQuery);

  final Database _inner;
  final Future<void> Function(Database database) _onRawQuery;
  bool closed = false;

  @override
  String get path => _inner.path;

  @override
  Future<void> close() {
    closed = true;
    return _inner.close();
  }

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    await _onRawQuery(_inner);
    return _inner.rawQuery(sql, arguments);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late _FakeResourceService resourceService;
  late FakeResourceRepository resourceRepository;
  late SettingsRepository settings;
  late GlossRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await getIt.reset();
    tempDir = await Directory.systemTemp.createTemp('gloss_repository_test_');
    resourceService = _FakeResourceService();
    resourceRepository = FakeResourceRepository();
    settings = SettingsRepository();
    await settings.init();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<ResourceRepository>(resourceRepository);
    repository = GlossRepository();
  });

  tearDown(() async {
    await getIt.reset();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('getGloss', () {
    late String dbPath;

    setUp(() async {
      dbPath = p.join(tempDir.path, 'eng.db');
      await _createGlossDatabase(
        dbPath,
        textRows: [
          {
            GlossSchema.textColId: 1,
            GlossSchema.textColText: 'in the beginning',
          },
          {GlossSchema.textColId: 2, GlossSchema.textColText: ''},
        ],
        verseRows: [
          {
            GlossSchema.versesColWordId: 'w1',
            GlossSchema.versesColText: 1,
            GlossSchema.versesColIsAi: 1,
          },
          {
            GlossSchema.versesColWordId: 'w-empty',
            GlossSchema.versesColText: 2,
            GlossSchema.versesColIsAi: 0,
          },
          {
            GlossSchema.versesColWordId: 'w-null',
            GlossSchema.versesColText: 99,
            GlossSchema.versesColIsAi: 0,
          },
        ],
      );
      resourceService.paths['eng'] = dbPath;
    });

    test(
      'returns gloss text and AI flag without querying acquisition',
      () async {
        final gloss = await repository.getGloss('eng', 'w1');

        expect(gloss?.gloss, 'in the beginning');
        expect(gloss?.isAiGenerated, isTrue);
        expect(resourceService.acquireCalls, 0);
      },
    );

    test('returns null when the word has no gloss row', () async {
      expect(await repository.getGloss('eng', 'missing'), isNull);
    });

    test('returns null when the joined gloss is null or empty', () async {
      expect(await repository.getGloss('eng', 'w-null'), isNull);
      expect(await repository.getGloss('eng', 'w-empty'), isNull);
    });

    test('opens each language database on demand and reuses handles', () async {
      await repository.getGloss('eng', 'w1');
      await repository.getGloss('eng', 'w1');
      expect(resourceService.pathCalls, 1);

      final secondPath = p.join(tempDir.path, 'spa.db');
      await _createGlossDatabase(
        secondPath,
        textRows: [
          {
            GlossSchema.textColId: 1,
            GlossSchema.textColText: 'en el principio',
          },
        ],
        verseRows: [
          {
            GlossSchema.versesColWordId: 'w1',
            GlossSchema.versesColText: 1,
            GlossSchema.versesColIsAi: 0,
          },
        ],
      );
      resourceService.paths['spa'] = secondPath;

      expect(
        (await repository.getGloss('spa', 'w1'))?.gloss,
        'en el principio',
      );
      expect(resourceService.pathCalls, 2);
    });

    test('coalesces concurrent opens for the same language', () async {
      resourceService.pathGate = Completer<void>();

      final first = repository.getGloss('eng', 'w1');
      final second = repository.getGloss('eng', 'w1');
      await pumpEventQueue();
      expect(resourceService.pathCalls, 1);

      resourceService.pathGate!.complete();
      final results = await Future.wait([first, second]);
      expect(results[0]?.gloss, 'in the beginning');
      expect(results[1]?.gloss, 'in the beginning');
      expect(resourceService.pathCalls, 1);
    });

    test('throws the missing error when the language is not local', () async {
      await expectLater(
        repository.getGloss('missing', 'w1'),
        throwsA(isA<ResourceMissingException>()),
      );
    });

    test(
      'throws the missing error when the file vanishes before open',
      () async {
        final vanishedPath = p.join(tempDir.path, 'vanished.db');
        resourceService.paths['vanished'] = vanishedPath;

        await expectLater(
          repository.getGloss('vanished', 'w1'),
          throwsA(isA<ResourceMissingException>()),
        );
        expect(
          resourceService.activeHandles(ResourceType.gloss, 'vanished'),
          0,
        );
      },
    );

    test('rethrows non-missing database failures', () async {
      final corruptPath = p.join(tempDir.path, 'corrupt.db');
      await File(corruptPath).writeAsString('not a sqlite database');
      resourceService.paths['corrupt'] = corruptPath;

      await expectLater(
        repository.getGloss('corrupt', 'w1'),
        throwsA(isNot(isA<ResourceMissingException>())),
      );
    });

    test(
      'retires the handle and rethrows non-missing query failures',
      () async {
        var opens = 0;
        final factory = _QueryFailingFactory(
          databaseFactoryFfi,
          (_) async => throw StateError('query failed'),
          () => opens++,
        );
        databaseFactory = factory;
        addTearDown(() => databaseFactory = databaseFactoryFfi);

        await expectLater(
          repository.getGloss('eng', 'w1'),
          throwsA(isA<StateError>()),
        );
        await pumpEventQueue();
        expect(factory.databases.single.closed, isTrue);
        expect(resourceService.activeHandles(ResourceType.gloss, 'eng'), 0);
        expect(opens, 1);
      },
    );

    test('translates a file that vanishes during query to missing', () async {
      final vanillaPath = p.join(tempDir.path, 'vanilla.db');
      await _createGlossDatabase(
        vanillaPath,
        textRows: [
          {GlossSchema.textColId: 1, GlossSchema.textColText: 'gloss'},
        ],
        verseRows: [
          {
            GlossSchema.versesColWordId: 'w1',
            GlossSchema.versesColText: 1,
            GlossSchema.versesColIsAi: 0,
          },
        ],
      );
      final vanishingPath = p.join(tempDir.path, 'vanishing.db');
      await File(vanillaPath).copy(vanishingPath);
      resourceService.paths['vanishing'] = vanishingPath;

      final factory = _QueryFailingFactory(databaseFactoryFfi, (_) async {
        if (await File(vanishingPath).exists()) {
          await File(vanishingPath).delete();
        }
        throw StateError('query failed');
      }, () {});
      databaseFactory = factory;
      addTearDown(() => databaseFactory = databaseFactoryFfi);

      await expectLater(
        repository.getGloss('vanishing', 'w1'),
        throwsA(isA<ResourceMissingException>()),
      );
      await pumpEventQueue();
      expect(factory.databases.single.closed, isTrue);
      expect(resourceService.activeHandles(ResourceType.gloss, 'vanishing'), 0);
    });

    test('reopens a handle after a resource change closes it', () async {
      expect(
        (await repository.getGloss('eng', 'w1'))?.gloss,
        'in the beginning',
      );

      final updatedPath = p.join(tempDir.path, 'updated.db');
      await _createGlossDatabase(
        updatedPath,
        textRows: [
          {GlossSchema.textColId: 1, GlossSchema.textColText: 'updated gloss'},
        ],
        verseRows: [
          {
            GlossSchema.versesColWordId: 'w1',
            GlossSchema.versesColText: 1,
            GlossSchema.versesColIsAi: 0,
          },
        ],
      );
      resourceService.paths['eng'] = updatedPath;

      await resourceService.releaseHandles(ResourceType.gloss, 'eng');

      expect((await repository.getGloss('eng', 'w1'))?.gloss, 'updated gloss');
      expect(resourceService.pathCalls, 2);
    });

    test(
      'registers a resource handle while a database handle is open',
      () async {
        expect(resourceService.activeHandles(ResourceType.gloss, 'eng'), 0);

        await repository.getGloss('eng', 'w1');
        expect(resourceService.activeHandles(ResourceType.gloss, 'eng'), 1);
        expect(resourceService.listenerCalls, 0);

        await resourceService.releaseHandles(ResourceType.gloss, 'eng');
        expect(resourceService.activeHandles(ResourceType.gloss, 'eng'), 0);
      },
    );

    test('unregisters the handle when opening fails', () async {
      final vanishedPath = p.join(tempDir.path, 'vanished_open.db');
      await _createGlossDatabase(
        vanishedPath,
        textRows: const [],
        verseRows: const [],
      );
      resourceService.paths['vanished_open'] = vanishedPath;
      resourceService.pathGate = Completer<void>();

      final pending = repository.getGloss('vanished_open', 'w1');
      await pumpEventQueue();
      await File(vanishedPath).delete();
      resourceService.pathGate!.complete();

      await expectLater(pending, throwsA(isA<ResourceMissingException>()));
      expect(
        resourceService.activeHandles(ResourceType.gloss, 'vanished_open'),
        0,
      );
    });
  });

  group('getTextDirection', () {
    test(
      'caches direction once per language from the resource repository',
      () async {
        resourceRepository.language = ResourceLanguage(
          code: 'eng',
          name: 'English',
          textDirection: ResourceLanguageTextDirection.rtl,
        );

        final first = await repository.getTextDirection('eng');
        final second = await repository.getTextDirection('eng');

        expect(first, ResourceLanguageTextDirection.rtl);
        expect(second, ResourceLanguageTextDirection.rtl);
        expect(resourceRepository.languageCalls, 1);
      },
    );

    test('defaults to ltr when the language is unknown', () async {
      expect(
        await repository.getTextDirection('eng'),
        ResourceLanguageTextDirection.ltr,
      );
    });

    test(
      'refreshes cached directions when the gloss language changes',
      () async {
        resourceRepository.language = ResourceLanguage(
          code: 'eng',
          name: 'English',
          textDirection: ResourceLanguageTextDirection.ltr,
        );
        expect(
          await repository.getTextDirection('eng'),
          ResourceLanguageTextDirection.ltr,
        );
        expect(resourceRepository.languageCalls, 1);

        resourceRepository.language = ResourceLanguage(
          code: 'spa',
          name: 'Spanish',
          textDirection: ResourceLanguageTextDirection.rtl,
        );
        await settings.glossLang.set('spa');

        expect(
          await repository.getTextDirection('eng'),
          ResourceLanguageTextDirection.rtl,
        );
        expect(resourceRepository.languageCalls, 2);
      },
    );
  });
}
