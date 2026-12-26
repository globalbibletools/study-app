import 'dart:async';
import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/data/bible_repository.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeResourceService implements ResourceService {
  _FakeResourceService(this.dbPath);

  final String dbPath;
  bool installed = false;
  int acquireCalls = 0;
  int pathCalls = 0;
  bool? lastRespectDeclineCache;
  Completer<void>? acquireGate;
  Object? acquireError;
  Future<void>? _pendingAcquire;

  @override
  Future<bool> resourceExists(ResourceType type, String id) async => installed;

  @override
  Future<String> getResourceLocalPath(ResourceType type, String id) async {
    pathCalls++;
    if (!installed) throw ResourceMissingException(type, id);
    return dbPath;
  }

  @override
  Future<ResourceHandle> getResourceHandle(
    ResourceType type,
    String id, {
    required ResourceHandleCallback onChange,
  }) async {
    return ResourceHandle(
      path: await getResourceLocalPath(type, id),
      close: () {},
    );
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
  }) {
    final pending = _pendingAcquire;
    if (pending != null) return pending;

    late final Future<void> future;
    future = _performAcquire(type, id, respectDeclineCache: respectDeclineCache)
        .whenComplete(() {
          if (identical(_pendingAcquire, future)) {
            _pendingAcquire = null;
          }
        });
    _pendingAcquire = future;
    return future;
  }

  Future<void> _performAcquire(
    ResourceType type,
    String id, {
    required bool respectDeclineCache,
  }) async {
    acquireCalls++;
    lastRespectDeclineCache = respectDeclineCache;
    if (acquireGate != null) await acquireGate!.future;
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
  late BibleService bibleService;

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('bible_service_test_');
    final dbPath = p.join(tempDir.path, 'test_bible.db');
    final rawDb = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE ${BibleSchema.bibleTextTable} (
            ${BibleSchema.colId} INTEGER PRIMARY KEY AUTOINCREMENT,
            ${BibleSchema.colReference} INTEGER NOT NULL,
            ${BibleSchema.colText} TEXT NOT NULL,
            ${BibleSchema.colFormat} TEXT NOT NULL
          );
        ''');
      },
    );
    await rawDb.insert(BibleSchema.bibleTextTable, {
      BibleSchema.colReference: 1001001,
      BibleSchema.colText:
          'In the beginning God created the heavens and the earth.',
      BibleSchema.colFormat: 'p',
    });
    await rawDb.close();

    await getIt.reset();
    resourceService = _FakeResourceService(dbPath);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<BibleRepository>(BibleRepository());
    bibleService = BibleService();
  });

  tearDown(() async {
    await getIt.reset();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'coalesces concurrent acquire-and-open into one open per bible',
    () async {
      resourceService.acquireGate = Completer<void>();

      final first = bibleService.getChapter(1, 1, bibleId: 'test_bible');
      final second = bibleService.getChapter(1, 1, bibleId: 'test_bible');
      for (var i = 0; i < 100 && resourceService.acquireCalls == 0; i++) {
        await pumpEventQueue(times: 1);
      }

      expect(resourceService.acquireCalls, 1);
      expect(resourceService.pathCalls, 1);

      resourceService.acquireGate!.complete();
      final chapters = await Future.wait([first, second]);

      expect(chapters[0].single.text, contains('In the beginning'));
      expect(chapters[1].single.text, contains('In the beginning'));
      expect(resourceService.acquireCalls, 1);
      expect(resourceService.pathCalls, 2);
      expect(resourceService.lastRespectDeclineCache, isFalse);

      final third = await bibleService.getChapter(1, 1, bibleId: 'test_bible');
      expect(third.single.text, contains('In the beginning'));
      expect(resourceService.pathCalls, 2);
    },
  );

  test('throws when acquisition is declined', () async {
    resourceService.acquireError = const ResourceAcquisitionDeclinedException(
      ResourceType.bible,
      'test_bible',
    );

    await expectLater(
      bibleService.getChapter(1, 1, bibleId: 'test_bible'),
      throwsA(isA<ResourceAcquisitionDeclinedException>()),
    );
    expect(resourceService.acquireCalls, 1);
  });

  test('does not acquire when acquire is false', () async {
    await expectLater(
      bibleService.getChapter(1, 1, bibleId: 'test_bible', acquire: false),
      throwsA(isA<ResourceAcquisitionFailedException>()),
    );
    expect(resourceService.acquireCalls, 0);
  });
}
