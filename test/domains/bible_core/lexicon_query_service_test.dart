import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/bible_core/lexicon_query_service.dart';
import 'package:path/path.dart' as p;
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter/services.dart';
import 'package:gbt/domains/bible_core/lexicon_database.dart';

Future<void> _createTestDatabase(
  String path, {
  int version = 2,
  String label = 'test',
}) async {
  final db = LexiconDatabase.open(path);
  try {
    await db
        .into(db.lexiconGrammarTable)
        .insert(
          LexiconGrammarTableCompanion.insert(
            id: const Value(1),
            grammarText: 'noun',
          ),
        );

    final entries = [('H0001', 1), ('G0002', 2)];
    for (final (strongsCode, lemmaId) in entries) {
      await db
          .into(db.lexiconStrongsTable)
          .insert(
            LexiconStrongsTableCompanion.insert(
              strongsCode: strongsCode,
              lemmaId: lemmaId,
            ),
          );
      await db
          .into(db.lexiconMeaningsTable)
          .insert(
            LexiconMeaningsTableCompanion.insert(
              lexId: Value(lemmaId * LexiconSchema.lemmaIdOffset),
              grammarId: const Value(1),
              lemma: '$label $strongsCode',
              definitionShort: Value('definition for $strongsCode'),
              comments: Value('comments for $strongsCode'),
              glosses: 'gloss for $strongsCode',
            ),
          );
    }
    if (version != db.schemaVersion) {
      await db.customStatement('PRAGMA user_version = $version');
    }
  } finally {
    await db.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late String hebrewPath;
  late String greekPath;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tempDir = await Directory.systemTemp.createTemp(
      'lexicon_query_service_test_',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async {
            if (call.method == 'getApplicationSupportDirectory') {
              return tempDir.path;
            }
            return null;
          },
        );
    hebrewPath = p.join(tempDir.path, 'sdbh.db');
    greekPath = p.join(tempDir.path, 'sdbg.db');
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('bundled database initialization', () {
    test('opens lazily and copies bundled assets on first query', () async {
      final queryService = LexiconQueryService();

      await pumpEventQueue();
      expect(File(hebrewPath).existsSync(), isFalse);
      expect(File(greekPath).existsSync(), isFalse);

      final hebrew = await queryService.getMeaningsForStrongs('H0001');
      expect(File(hebrewPath).existsSync(), isTrue);
      expect(File(greekPath).existsSync(), isFalse);
      expect(hebrew, isNotEmpty);

      final greek = await queryService.getMeaningsForStrongs('G0002');
      expect(File(greekPath).existsSync(), isTrue);
      expect(greek, isNotEmpty);
    });

    test('reuses existing databases with current versions', () async {
      await _createTestDatabase(hebrewPath, label: 'hebrew');
      await _createTestDatabase(greekPath, label: 'greek');
      final queryService = LexiconQueryService();

      final hebrew = await queryService.getMeaningsForStrongs('H0001');
      final greek = await queryService.getMeaningsForStrongs('G0002');

      expect(hebrew.single.lemma, 'hebrew H0001');
      expect(greek.single.lemma, 'greek G0002');
    });

    test('refreshes databases from assets on version mismatch', () async {
      await _createTestDatabase(hebrewPath, version: 12, label: 'stale-hebrew');
      await _createTestDatabase(greekPath, version: 13, label: 'stale-greek');
      final queryService = LexiconQueryService();

      final hebrew = await queryService.getMeaningsForStrongs('H0001');
      final greek = await queryService.getMeaningsForStrongs('G0002');

      expect(hebrew, isNotEmpty);
      expect(greek, isNotEmpty);
      expect(
        hebrew.map((meaning) => meaning.lemma),
        isNot(contains('stale-hebrew H0001')),
      );
      expect(
        greek.map((meaning) => meaning.lemma),
        isNot(contains('stale-greek G0002')),
      );
    });
  });

  group('routing', () {
    setUp(() async {
      await _createTestDatabase(hebrewPath, label: 'hebrew');
      await _createTestDatabase(greekPath, label: 'greek');
    });

    test('routes Hebrew Strongs codes to the Hebrew database', () async {
      final queryService = LexiconQueryService();

      final meanings = await queryService.getMeaningsForStrongs('H0001');

      expect(meanings.single.lemma, 'hebrew H0001');
    });

    test('routes Greek Strongs codes to the Greek database', () async {
      final queryService = LexiconQueryService();

      final meanings = await queryService.getMeaningsForStrongs('G0002');

      expect(meanings.single.lemma, 'greek G0002');
    });
  });
}
