import 'dart:async';
import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/bible_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:path/path.dart' as p;
import 'package:scripture/scripture_core.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:gbt/domains/bible_core/bible_database.dart';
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
  final Map<ResourceType, List<void Function(ResourceType, String)>>
  _listeners = {};
  int pathCalls = 0;
  int listenerCalls = 0;
  Completer<void>? pathGate;

  @override
  Future<String> getResourceLocalPath(ResourceType type, String id) async {
    final handle = await getResourceHandle(type, id, onChange: (_) async {});
    handle.close();
    return handle.path;
  }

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
  void addResourceChangeListener(
    ResourceType type,
    void Function(ResourceType type, String id) listener,
  ) {
    listenerCalls++;
    (_listeners[type] ??= []).add(listener);
  }

  @override
  void removeResourceChangeListener(
    ResourceType type,
    void Function(ResourceType type, String id) listener,
  ) {
    _listeners[type]?.remove(listener);
  }

  void emitResourceChange(ResourceType type, String id) {
    for (final listener in List.of(_listeners[type] ?? const [])) {
      listener(type, id);
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _GatedDatabaseOpener {
  _GatedDatabaseOpener(this._gate, this._queryStarted);

  final Future<void> _gate;
  final Completer<void> _queryStarted;
  final List<_GatedInterceptor> interceptors = [];

  BibleDatabase open(String path) {
    final raw = sqlite3.sqlite3.open(path, mode: sqlite3.OpenMode.readOnly);
    final interceptor = _GatedInterceptor(_gate, _queryStarted);
    interceptors.add(interceptor);
    final executor = NativeDatabase.opened(
      raw,
      enableMigrations: false,
    ).interceptWith(interceptor);
    return BibleDatabase(executor);
  }
}

class _GatedInterceptor extends QueryInterceptor {
  _GatedInterceptor(this._gate, this._queryStarted);

  final Future<void> _gate;
  final Completer<void> _queryStarted;
  bool closed = false;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (!_queryStarted.isCompleted) {
      _queryStarted.complete();
    }
    await _gate;
    return executor.runSelect(statement, args);
  }

  @override
  Future<void> close(QueryExecutor inner) {
    closed = true;
    return inner.close();
  }
}

Future<void> _createBibleDatabase(
  String path, {
  required List<Map<String, Object?>> rows,
}) async {
  final database = BibleDatabase(NativeDatabase(File(path)));
  try {
    await database.customSelect('SELECT 1').get();
    for (final row in rows) {
      await database
          .into(database.bibleTextTable)
          .insert(
            BibleTextTableCompanion.insert(
              reference: row[BibleSchema.colReference] as int,
              verseText: row[BibleSchema.colText] as String,
              format: row[BibleSchema.colFormat] as String,
            ),
          );
    }
  } finally {
    await database.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late _FakeResourceService resourceService;
  late BibleQueryService queryService;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await getIt.reset();
    tempDir = await Directory.systemTemp.createTemp(
      'bible_query_service_test_',
    );
    resourceService = _FakeResourceService();
    getIt.registerSingleton<ResourceService>(resourceService);
    queryService = BibleQueryService();
  });

  tearDown(() async {
    await getIt.reset();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Reference packed integer encoding & decoding', () {
    test('encodes Reference into 32-bit BBCCCVVV integer', () {
      const ref = Reference(bookId: 8, chapter: 4, verse: 17);
      expect(ref.toPackedInt, 8004017);
    });

    test('decodes 32-bit BBCCCVVV integer into Reference', () {
      final ref = Reference.fromPackedInt(8004017);
      expect(ref.bookId, 8);
      expect(ref.chapter, 4);
      expect(ref.verse, 17);
    });

    test('round-trip packing and unpacking preserves values', () {
      for (final bookId in [1, 19, 40, 66]) {
        for (final chapter in [1, 23, 119, 150]) {
          for (final verse in [1, 15, 99, 176]) {
            final original = Reference(
              bookId: bookId,
              chapter: chapter,
              verse: verse,
            );
            final unpacked = Reference.fromPackedInt(original.toPackedInt);
            expect(unpacked, equals(original));
          }
        }
      }
    });
  });

  group('getVerses', () {
    late String dbPath;

    setUp(() async {
      dbPath = p.join(tempDir.path, 'test_bible.db');
      await _createBibleDatabase(
        dbPath,
        rows: [
          {
            BibleSchema.colReference: 8004017,
            BibleSchema.colText:
                'And the women said: There is a son born to Naomi.',
            BibleSchema.colFormat: 'p',
          },
          {
            BibleSchema.colReference: 19023000,
            BibleSchema.colText: 'The Lord is My Shepherd',
            BibleSchema.colFormat: 's1',
          },
          {
            BibleSchema.colReference: 19023001,
            BibleSchema.colText: 'The LORD is my shepherd;',
            BibleSchema.colFormat: 'q1',
          },
          {
            BibleSchema.colReference: 19023001,
            BibleSchema.colText: 'I shall not want.',
            BibleSchema.colFormat: 'q2',
          },
        ],
      );
      resourceService.paths['test_bible'] = dbPath;
    });

    test('empty reference list returns empty map', () async {
      final verses = await queryService.getVerses({'test_bible'}, []);
      expect(verses, isEmpty);
      expect(resourceService.pathCalls, 0);
    });

    test('empty bible set returns empty map', () async {
      const ruth417 = Reference(bookId: 8, chapter: 4, verse: 17);
      final verses = await queryService.getVerses({}, [ruth417]);
      expect(verses, isEmpty);
      expect(resourceService.pathCalls, 0);
    });

    test('queries single verse correctly', () async {
      const ruth417 = Reference(bookId: 8, chapter: 4, verse: 17);
      final verses = await queryService.getVerses({'test_bible'}, [ruth417]);
      expect(verses['test_bible']!.length, 1);
      expect(
        verses['test_bible']![ruth417],
        'And the women said: There is a son born to Naomi.',
      );
    });

    test(
      'joins multi-row poetic lines with space and excludes section headers',
      () async {
        const psalm231 = Reference(bookId: 19, chapter: 23, verse: 1);
        final verses = await queryService.getVerses({'test_bible'}, [psalm231]);
        expect(verses['test_bible']!.length, 1);
        expect(
          verses['test_bible']![psalm231],
          'The LORD is my shepherd; I shall not want.',
        );
      },
    );

    test(
      'queries multiple references and ignores unseeded references',
      () async {
        const ruth417 = Reference(bookId: 8, chapter: 4, verse: 17);
        const psalm231 = Reference(bookId: 19, chapter: 23, verse: 1);
        const missingRef = Reference(bookId: 1, chapter: 1, verse: 1);

        final verses = await queryService.getVerses(
          {'test_bible'},
          [ruth417, psalm231, missingRef],
        );
        expect(verses['test_bible']!.length, 2);
        expect(verses['test_bible']!.containsKey(missingRef), isFalse);
      },
    );

    test('queries a set of bibles and returns per-bible results', () async {
      const ruth417 = Reference(bookId: 8, chapter: 4, verse: 17);
      final secondPath = p.join(tempDir.path, 'second_bible.db');
      await _createBibleDatabase(
        secondPath,
        rows: [
          {
            BibleSchema.colReference: ruth417.toPackedInt,
            BibleSchema.colText: 'Second translation verse',
            BibleSchema.colFormat: 'p',
          },
        ],
      );
      resourceService.paths['second_bible'] = secondPath;

      final verses = await queryService.getVerses(
        {'test_bible', 'second_bible'},
        [ruth417],
      );

      expect(verses.keys, containsAll(['test_bible', 'second_bible']));
      expect(
        verses['test_bible']![ruth417],
        'And the women said: There is a son born to Naomi.',
      );
      expect(verses['second_bible']![ruth417], 'Second translation verse');
    });

    test(
      'throws the missing error when a queried bible is not local',
      () async {
        const ruth417 = Reference(bookId: 8, chapter: 4, verse: 17);
        await expectLater(
          queryService.getVerses({'test_bible', 'missing_bible'}, [ruth417]),
          throwsA(isA<ResourceMissingException>()),
        );
      },
    );

    test('handles large reference lists (> 500) by chunking safely', () async {
      final refs = <Reference>[];
      for (var i = 1; i <= 550; i++) {
        refs.add(Reference(bookId: 19, chapter: 1, verse: i));
      }
      final verses = await queryService.getVerses({'test_bible'}, refs);
      expect(verses['test_bible'], isA<Map<Reference, String>>());
    });

    test('stripParatext removes footnotes and character markers cleanly', () {
      const raw =
          r'In the beginning \f + \ft Some footnote\f* God created \add the heavens\add* and the earth.';
      final cleaned = BibleQueryService.stripParatext(raw);
      expect(
        cleaned,
        'In the beginning God created the heavens and the earth.',
      );
    });
  });

  group('getChapter', () {
    late String dbPath;

    setUp(() async {
      dbPath = p.join(tempDir.path, 'chapter_bible.db');
      await _createBibleDatabase(
        dbPath,
        rows: [
          {
            BibleSchema.colReference: 1001001,
            BibleSchema.colText: 'In the beginning',
            BibleSchema.colFormat: 'p',
          },
          {
            BibleSchema.colReference: 1001002,
            BibleSchema.colText: 'And the earth was formless',
            BibleSchema.colFormat: 'q1',
          },
          {
            BibleSchema.colReference: 1002001,
            BibleSchema.colText: 'Chapter two',
            BibleSchema.colFormat: 'p',
          },
        ],
      );
      resourceService.paths['test_bible'] = dbPath;
    });

    test('returns the requested chapter lines from the bible', () async {
      final lines = await queryService.getChapter('test_bible', 1, 1);

      expect(lines, hasLength(2));
      expect(lines[0].bookChapterVerse, 1001001);
      expect(lines[0].text, 'In the beginning');
      expect(lines[0].format, ParagraphFormat.p);
      expect(lines[1].bookChapterVerse, 1001002);
      expect(lines[1].format, ParagraphFormat.q1);
    });

    test('opens each bible id on demand and reuses its handle', () async {
      final secondPath = p.join(tempDir.path, 'second_bible.db');
      await _createBibleDatabase(
        secondPath,
        rows: [
          {
            BibleSchema.colReference: 1001001,
            BibleSchema.colText: 'Second translation',
            BibleSchema.colFormat: 'p',
          },
        ],
      );
      resourceService.paths['second_bible'] = secondPath;

      final first = await queryService.getChapter('test_bible', 1, 1);
      final second = await queryService.getChapter('second_bible', 1, 1);
      expect(first.first.text, 'In the beginning');
      expect(second.single.text, 'Second translation');
      expect(resourceService.pathCalls, 2);

      await queryService.getChapter('test_bible', 1, 1);
      await queryService.getChapter('second_bible', 1, 1);
      expect(resourceService.pathCalls, 2);
    });

    test('coalesces concurrent opens for the same bible id', () async {
      resourceService.pathGate = Completer<void>();

      final first = queryService.getChapter('test_bible', 1, 1);
      final second = queryService.getChapter('test_bible', 1, 1);
      await pumpEventQueue();
      expect(resourceService.pathCalls, 1);

      resourceService.pathGate!.complete();
      final chapters = await Future.wait([first, second]);
      expect(chapters[0].first.text, 'In the beginning');
      expect(chapters[1].first.text, 'In the beginning');
      expect(resourceService.pathCalls, 1);
    });

    test('throws the missing error when the bible is not local', () async {
      await expectLater(
        queryService.getChapter('missing_bible', 1, 1),
        throwsA(isA<ResourceMissingException>()),
      );
    });

    test(
      'throws the missing error when the file vanishes before open',
      () async {
        final vanishedPath = p.join(tempDir.path, 'vanished.db');
        resourceService.paths['vanished'] = vanishedPath;

        await expectLater(
          queryService.getChapter('vanished', 1, 1),
          throwsA(isA<ResourceMissingException>()),
        );
      },
    );

    test('rethrows non-missing database failures', () async {
      final corruptPath = p.join(tempDir.path, 'corrupt.db');
      await File(corruptPath).writeAsString('not a sqlite database');
      resourceService.paths['corrupt'] = corruptPath;

      await expectLater(
        queryService.getChapter('corrupt', 1, 1),
        throwsA(isNot(isA<ResourceMissingException>())),
      );
    });

    test('retries a pending open when a resource change arrives', () async {
      final updatedPath = p.join(tempDir.path, 'pending_updated.db');
      await _createBibleDatabase(
        updatedPath,
        rows: [
          {
            BibleSchema.colReference: 1001001,
            BibleSchema.colText: 'Pending updated translation',
            BibleSchema.colFormat: 'p',
          },
        ],
      );

      resourceService.pathGate = Completer<void>();
      final pending = queryService.getChapter('test_bible', 1, 1);
      await pumpEventQueue();

      resourceService.paths['test_bible'] = updatedPath;
      final released = resourceService.releaseHandles(
        ResourceType.bible,
        'test_bible',
      );
      resourceService.pathGate!.complete();
      await released;

      final lines = await pending;
      expect(lines.first.text, 'Pending updated translation');
    });

    test('defers closing a handle until in-flight queries finish', () async {
      final updatedPath = p.join(tempDir.path, 'leased_updated.db');
      await _createBibleDatabase(
        updatedPath,
        rows: [
          {
            BibleSchema.colReference: 1001001,
            BibleSchema.colText: 'Updated translation',
            BibleSchema.colFormat: 'p',
          },
        ],
      );

      final gate = Completer<void>();
      final queryStarted = Completer<void>();
      final opener = _GatedDatabaseOpener(gate.future, queryStarted);
      final registry = DatabaseRegistry(ResourceType.bible, opener.open);

      Future<String> readFirstChapter() {
        return registry.query('test_bible', (database) async {
          final table = database.bibleTextTable;
          final rows =
              await (database.select(table)
                    ..where((row) => row.reference.equals(1001001))
                    ..orderBy([(row) => OrderingTerm.asc(row.id)]))
                  .get();
          return rows.first.verseText;
        });
      }

      final first = readFirstChapter();
      await queryStarted.future;

      resourceService.paths['test_bible'] = updatedPath;
      final released = resourceService.releaseHandles(
        ResourceType.bible,
        'test_bible',
      );
      await pumpEventQueue();
      final firstHandle = opener.interceptors.single;
      expect(firstHandle.closed, isFalse);

      final second = readFirstChapter();
      await pumpEventQueue();
      expect(opener.interceptors, hasLength(1));

      gate.complete();
      await released;
      expect(await first, 'In the beginning');
      expect(await second, 'Updated translation');
      expect(firstHandle.closed, isTrue);
      expect(opener.interceptors, hasLength(2));
    });

    test('reopens a handle after a resource change closes it', () async {
      expect(
        (await queryService.getChapter('test_bible', 1, 1)).first.text,
        'In the beginning',
      );

      final updatedPath = p.join(tempDir.path, 'updated_bible.db');
      await _createBibleDatabase(
        updatedPath,
        rows: [
          {
            BibleSchema.colReference: 1001001,
            BibleSchema.colText: 'Updated translation',
            BibleSchema.colFormat: 'p',
          },
        ],
      );
      resourceService.paths['test_bible'] = updatedPath;

      await resourceService.releaseHandles(ResourceType.bible, 'test_bible');

      final lines = await queryService.getChapter('test_bible', 1, 1);
      expect(lines.first.text, 'Updated translation');
      expect(resourceService.pathCalls, 2);
    });

    test(
      'registers a resource handle while a database handle is open',
      () async {
        expect(
          resourceService.activeHandles(ResourceType.bible, 'test_bible'),
          0,
        );

        await queryService.getChapter('test_bible', 1, 1);
        expect(
          resourceService.activeHandles(ResourceType.bible, 'test_bible'),
          1,
        );
        expect(resourceService.listenerCalls, 0);

        await resourceService.releaseHandles(ResourceType.bible, 'test_bible');
        expect(
          resourceService.activeHandles(ResourceType.bible, 'test_bible'),
          0,
        );
      },
    );

    test('unregisters the handle when opening fails', () async {
      final vanishedPath = p.join(tempDir.path, 'vanished_open.db');
      await _createBibleDatabase(vanishedPath, rows: const []);
      resourceService.paths['vanished_open'] = vanishedPath;
      resourceService.pathGate = Completer<void>();

      final pending = queryService.getChapter('vanished_open', 1, 1);
      await pumpEventQueue();
      await File(vanishedPath).delete();
      resourceService.pathGate!.complete();

      await expectLater(pending, throwsA(isA<ResourceMissingException>()));
      expect(
        resourceService.activeHandles(ResourceType.bible, 'vanished_open'),
        0,
      );
    });
  });
}
