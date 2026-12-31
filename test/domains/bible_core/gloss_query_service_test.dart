import 'dart:async';
import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/bible_core/gloss_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:path/path.dart' as p;
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:gbt/domains/bible_core/gloss_database.dart';
import 'package:gbt/domains/resources/database_registry.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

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
  final db = GlossDatabase(NativeDatabase(File(path)));
  try {
    await db.customSelect('SELECT 1').get();
    for (final row in textRows) {
      await db
          .into(db.glossTextTable)
          .insert(
            GlossTextTableCompanion.insert(
              id: Value(row[GlossSchema.textColId] as int),
              glossText: row[GlossSchema.textColText] as String,
            ),
          );
    }
    for (final row in verseRows) {
      await db
          .into(db.glossVersesTable)
          .insert(
            GlossVersesTableCompanion.insert(
              wordId: row[GlossSchema.versesColWordId] as String,
              textId: Value(row[GlossSchema.versesColText] as int?),
              isAi: Value(row[GlossSchema.versesColIsAi] as int),
            ),
          );
    }
  } finally {
    await db.close();
  }
}

class _FailingQueryOpener {
  _FailingQueryOpener(this._onSelect);

  final Future<void> Function() _onSelect;
  final List<_FailingInterceptor> interceptors = [];
  int opens = 0;

  GlossDatabase open(String path) {
    opens++;
    final raw = sqlite3.sqlite3.open(path, mode: sqlite3.OpenMode.readOnly);
    final interceptor = _FailingInterceptor(_onSelect);
    interceptors.add(interceptor);
    final executor = NativeDatabase.opened(
      raw,
      enableMigrations: false,
    ).interceptWith(interceptor);
    return GlossDatabase(executor);
  }
}

class _FailingInterceptor extends QueryInterceptor {
  _FailingInterceptor(this._onSelect);

  final Future<void> Function() _onSelect;
  bool closed = false;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    await _onSelect();
    return executor.runSelect(statement, args);
  }

  @override
  Future<void> close(QueryExecutor inner) {
    closed = true;
    return inner.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late _FakeResourceService resourceService;
  late GlossQueryService queryService;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await getIt.reset();
    tempDir = await Directory.systemTemp.createTemp(
      'gloss_query_service_test_',
    );
    resourceService = _FakeResourceService();
    getIt.registerSingleton<ResourceService>(resourceService);
    queryService = GlossQueryService();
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
        final gloss = await queryService.getGloss('eng', 'w1');

        expect(gloss?.text, 'in the beginning');
        expect(gloss?.isAiGenerated, isTrue);
        expect(resourceService.acquireCalls, 0);
      },
    );

    test('returns null when the word has no gloss row', () async {
      expect(await queryService.getGloss('eng', 'missing'), isNull);
    });

    test('returns null when the joined gloss is null or empty', () async {
      expect(await queryService.getGloss('eng', 'w-null'), isNull);
      expect(await queryService.getGloss('eng', 'w-empty'), isNull);
    });

    test('opens each language database on demand and reuses handles', () async {
      await queryService.getGloss('eng', 'w1');
      await queryService.getGloss('eng', 'w1');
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
        (await queryService.getGloss('spa', 'w1'))?.text,
        'en el principio',
      );
      expect(resourceService.pathCalls, 2);
    });

    test('coalesces concurrent opens for the same language', () async {
      resourceService.pathGate = Completer<void>();

      final first = queryService.getGloss('eng', 'w1');
      final second = queryService.getGloss('eng', 'w1');
      await pumpEventQueue();
      expect(resourceService.pathCalls, 1);

      resourceService.pathGate!.complete();
      final results = await Future.wait([first, second]);
      expect(results[0]?.text, 'in the beginning');
      expect(results[1]?.text, 'in the beginning');
      expect(resourceService.pathCalls, 1);
    });

    test('throws the missing error when the language is not local', () async {
      await expectLater(
        queryService.getGloss('missing', 'w1'),
        throwsA(isA<ResourceMissingException>()),
      );
    });

    test(
      'throws the missing error when the file vanishes before open',
      () async {
        final vanishedPath = p.join(tempDir.path, 'vanished.db');
        resourceService.paths['vanished'] = vanishedPath;

        await expectLater(
          queryService.getGloss('vanished', 'w1'),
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
        queryService.getGloss('corrupt', 'w1'),
        throwsA(isNot(isA<ResourceMissingException>())),
      );
    });

    test(
      'retires the handle and rethrows non-missing query failures',
      () async {
        final opener = _FailingQueryOpener(
          () async => throw StateError('query failed'),
        );
        final registry = DatabaseRegistry(ResourceType.gloss, opener.open);

        await expectLater(
          registry.query(
            'eng',
            (database) => database.select(database.glossVersesTable).get(),
          ),
          throwsA(isA<StateError>()),
        );
        await pumpEventQueue();
        expect(opener.interceptors.single.closed, isTrue);
        expect(resourceService.activeHandles(ResourceType.gloss, 'eng'), 0);
        expect(opener.opens, 1);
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

      final opener = _FailingQueryOpener(() async {
        if (await File(vanishingPath).exists()) {
          await File(vanishingPath).delete();
        }
        throw StateError('query failed');
      });
      final registry = DatabaseRegistry(ResourceType.gloss, opener.open);

      await expectLater(
        registry.query(
          'vanishing',
          (database) => database.select(database.glossVersesTable).get(),
        ),
        throwsA(isA<ResourceMissingException>()),
      );
      await pumpEventQueue();
      expect(opener.interceptors.single.closed, isTrue);
      expect(resourceService.activeHandles(ResourceType.gloss, 'vanishing'), 0);
    });

    test('reopens a handle after a resource change closes it', () async {
      expect(
        (await queryService.getGloss('eng', 'w1'))?.text,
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

      expect((await queryService.getGloss('eng', 'w1'))?.text, 'updated gloss');
      expect(resourceService.pathCalls, 2);
    });

    test(
      'registers a resource handle while a database handle is open',
      () async {
        expect(resourceService.activeHandles(ResourceType.gloss, 'eng'), 0);

        await queryService.getGloss('eng', 'w1');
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

      final pending = queryService.getGloss('vanished_open', 'w1');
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
}
