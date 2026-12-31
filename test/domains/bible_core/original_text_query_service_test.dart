import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/original_text_query_service.dart';
import 'package:gbt/domains/bible_core/word.dart';
import 'package:path/path.dart' as p;
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter/services.dart';
import 'package:gbt/domains/bible_core/original_text_database.dart';

Future<void> _createTestDatabase(
  String path, {
  int version = HebrewGreekSchema.databaseVersion,
  bool seed = true,
}) async {
  final db = OriginalTextDatabase.open(path);
  try {
    await db.customSelect('SELECT 1').get();
    if (seed) await _seed(db);
    if (version != db.schemaVersion) {
      await db.customStatement('PRAGMA user_version = $version');
    }
  } finally {
    await db.close();
  }
}

Future<void> _seed(OriginalTextDatabase db) async {
  final verses = [
    ('01001001', 1, 1, 1),
    ('01001002', 1, 1, 2),
    ('08004017', 8, 4, 17),
    ('08004022', 8, 4, 22),
    ('43003016', 43, 3, 16),
  ];
  for (final (verseId, book, chapter, verse) in verses) {
    await db
        .into(db.originalVersesTable)
        .insert(
          OriginalVersesTableCompanion.insert(
            verseId: verseId,
            book: book,
            chapter: chapter,
            verse: verse,
          ),
        );
  }

  final texts = [
    'בְּרֵאשִׁית',
    'בָּרָא',
    'אֱלֹהִים',
    'דָּוִד',
    'λόγος',
    'דָּבָר',
    'דֶּרֶךְ',
  ];
  for (var i = 0; i < texts.length; i++) {
    final text = texts[i];
    await db
        .into(db.originalTextTable)
        .insert(
          OriginalTextTableCompanion.insert(
            id: Value(i + 1),
            textValue: text,
            noPunctuation: removePunctuation(text),
            normalized: normalizeHebrewGreek(text),
          ),
        );
  }

  final grammars = ['N-csc', 'N-mp', 'V-Qal-Perf-3ms'];
  for (var i = 0; i < grammars.length; i++) {
    await db
        .into(db.originalGrammarTable)
        .insert(
          OriginalGrammarTableCompanion.insert(
            id: Value(i + 1),
            grammarText: grammars[i],
          ),
        );
  }

  final strongs = [
    (1, 'H7225', 'H7225root'),
    (2, 'H1254', 'H1254root'),
    (3, 'H430', null),
    (4, 'H1732', 'H1732root'),
    (5, 'G3056', 'G3056root'),
  ];
  for (final (id, code, root) in strongs) {
    await db
        .into(db.originalStrongsTable)
        .insert(
          OriginalStrongsTableCompanion.insert(
            id: Value(id),
            code: code,
            root: Value(root),
          ),
        );
  }

  final words = [
    ('w1', '01001001', 1, 1, 1),
    ('w2', '01001001', 2, 2, 2),
    ('w3', '01001002', 3, 2, 3),
    ('w4', '08004017', 4, 2, 4),
    ('w4b', '08004017', 6, 2, 4),
    ('w5', '08004022', 4, 2, 4),
    ('w6', '43003016', 5, 3, 5),
  ];
  for (final (wordId, verseId, text, grammar, strongs) in words) {
    await db
        .into(db.originalWordsTable)
        .insert(
          OriginalWordsTableCompanion.insert(
            wordId: wordId,
            verseId: verseId,
            textId: text,
            grammar: grammar,
            strongs: strongs,
          ),
        );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const ruth417 = Reference(bookId: 8, chapter: 4, verse: 17);
  const ruth422 = Reference(bookId: 8, chapter: 4, verse: 22);
  const genesis11 = Reference(bookId: 1, chapter: 1, verse: 1);
  const john316 = Reference(bookId: 43, chapter: 3, verse: 16);

  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tempDir = await Directory.systemTemp.createTemp(
      'original_text_query_service_test_',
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
    dbPath = p.join(tempDir.path, 'hebrew_greek.db');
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
    test('opens lazily and copies the bundled asset on first query', () async {
      final queryService = OriginalTextQueryService();

      await pumpEventQueue();
      expect(File(dbPath).existsSync(), isFalse);

      final versification = await queryService.getVersification();

      expect(File(dbPath).existsSync(), isTrue);
      expect(versification[(1, 1)], 31);
    });

    test('reuses an existing database with the current version', () async {
      await _createTestDatabase(dbPath);
      final queryService = OriginalTextQueryService();

      final versification = await queryService.getVersification();

      expect(versification, {(1, 1): 2, (8, 4): 2, (43, 3): 1});
    });

    test('refreshes the database from assets on version mismatch', () async {
      await _createTestDatabase(dbPath, version: 12);
      final queryService = OriginalTextQueryService();

      final versification = await queryService.getVersification();

      expect(versification[(1, 1)], 31);
      expect(versification.length, greaterThan(100));
    });
  });

  group('queries', () {
    late OriginalTextQueryService queryService;

    setUp(() async {
      await _createTestDatabase(dbPath);
      queryService = OriginalTextQueryService();
    });

    test('getChapter returns chapter words ordered by word id', () async {
      final words = await queryService.getChapter(8, 4);

      expect(words.map((word) => word.id), ['w4', 'w4b', 'w5']);
      expect(words.map((word) => word.reference), [ruth417, ruth417, ruth422]);
      expect(words.map((word) => word.text), ['דָּוִד', 'דָּבָר', 'דָּוִד']);
    });

    test('getWordForId returns the word or null when missing', () async {
      final word = await queryService.getWordForId('w1');

      expect(word?.id, 'w1');
      expect(word?.reference, genesis11);
      expect(word?.text, 'בְּרֵאשִׁית');
      expect(await queryService.getWordForId('missing'), isNull);
    });

    test('getStrongsAndGrammar returns the code and grammar', () async {
      expect(await queryService.getStrongsAndGrammar('w1'), ('H7225', 'N-csc'));
      expect(await queryService.getStrongsAndGrammar('missing'), isNull);
    });

    test('strongs queries return ordered distinct references', () async {
      expect(await queryService.allVersesForStrongsCode('H1732'), [
        ruth417,
        ruth422,
      ]);
      expect(await queryService.allVersesForStrongsCode('missing'), isEmpty);
      expect(await queryService.countVersesForStrongsCode('H1732'), 2);
      expect(await queryService.countVersesForStrongsCode('missing'), 0);
    });

    test('versesForStrongsCodePage pages through references', () async {
      expect(
        await queryService.versesForStrongsCodePage(
          'H1732',
          offset: 0,
          limit: 1,
        ),
        [ruth417],
      );
      expect(
        await queryService.versesForStrongsCodePage(
          'H1732',
          offset: 1,
          limit: 1,
        ),
        [ruth422],
      );
      expect(
        await queryService.versesForStrongsCodePage(
          'H1732',
          offset: 2,
          limit: 1,
        ),
        isEmpty,
      );
    });

    test('strongsCodeRoot returns the root or null', () async {
      expect(await queryService.strongsCodeRoot('H1732'), 'H1732root');
      expect(await queryService.strongsCodeRoot('H430'), isNull);
      expect(await queryService.strongsCodeRoot('missing'), isNull);
    });

    test('wordsForVerse optionally includes strongs codes', () async {
      final withoutStrongs = await queryService.wordsForVerse(ruth417);
      expect(withoutStrongs.map((word) => word.id), ['w4', 'w4b']);
      expect(withoutStrongs.map((word) => word.strongsCode), [null, null]);

      final withStrongs = await queryService.wordsForVerse(
        ruth417,
        includeStrongs: true,
      );
      expect(withStrongs.map((word) => word.id), ['w4', 'w4b']);
      expect(withStrongs.map((word) => word.strongsCode), ['H1732', 'H1732']);
    });

    test(
      'getWordsStartingWith normalizes the prefix and honors limit',
      () async {
        final daledWords = [
          normalizeHebrewGreek('דָּוִד'),
          normalizeHebrewGreek('דָּבָר'),
          normalizeHebrewGreek('דֶּרֶךְ'),
        ];

        expect(await queryService.getWordsStartingWith('ד'), daledWords);
        expect(
          await queryService.getWordsStartingWith('ד', limit: 2),
          daledWords.take(2).toList(),
        );
        expect(await queryService.getWordsStartingWith('ΛΟ'), [
          normalizeHebrewGreek('λόγος'),
        ]);
        expect(await queryService.getWordsStartingWith(''), isEmpty);
        expect(await queryService.getWordsStartingWith('!!!'), isEmpty);
      },
    );

    test('searchVersesByNormalizedWords requires all words', () async {
      final david = normalizeHebrewGreek('דָּוִד');
      final bereshit = normalizeHebrewGreek('בְּרֵאשִׁית');
      final bara = normalizeHebrewGreek('בָּרָא');

      expect(await queryService.searchVersesByNormalizedWords([david]), [
        ruth417,
        ruth422,
      ]);
      expect(await queryService.searchVersesByNormalizedWords([david, david]), [
        ruth417,
        ruth422,
      ]);
      expect(
        await queryService.searchVersesByNormalizedWords([bereshit, bara]),
        [genesis11],
      );
      expect(
        await queryService.searchVersesByNormalizedWords([david, bereshit]),
        isEmpty,
      );
      expect(await queryService.searchVersesByNormalizedWords([]), isEmpty);
    });

    test('countSearchVersesByNormalizedWords counts matching verses', () async {
      final david = normalizeHebrewGreek('דָּוִד');
      final bereshit = normalizeHebrewGreek('בְּרֵאשִׁית');
      final bara = normalizeHebrewGreek('בָּרָא');

      expect(await queryService.countSearchVersesByNormalizedWords([david]), 2);
      expect(
        await queryService.countSearchVersesByNormalizedWords([bereshit, bara]),
        1,
      );
      expect(
        await queryService.countSearchVersesByNormalizedWords([
          david,
          bereshit,
        ]),
        0,
      );
      expect(await queryService.countSearchVersesByNormalizedWords([]), 0);
    });

    test('searchVersesByNormalizedWordsPage pages through results', () async {
      final david = normalizeHebrewGreek('דָּוִד');

      expect(
        await queryService.searchVersesByNormalizedWordsPage(
          [david],
          offset: 0,
          limit: 1,
        ),
        [ruth417],
      );
      expect(
        await queryService.searchVersesByNormalizedWordsPage(
          [david],
          offset: 1,
          limit: 1,
        ),
        [ruth422],
      );
      expect(
        await queryService.searchVersesByNormalizedWordsPage(
          [david],
          offset: 2,
          limit: 1,
        ),
        isEmpty,
      );
      expect(
        await queryService.searchVersesByNormalizedWordsPage(
          [],
          offset: 0,
          limit: 1,
        ),
        isEmpty,
      );
    });

    test('searchExactMatchNoPunctuation strips punctuation', () async {
      expect(await queryService.searchExactMatchNoPunctuation('דָּוִד!'), [
        ruth417,
        ruth422,
      ]);
      expect(await queryService.searchExactMatchNoPunctuation('!!!'), isEmpty);
      expect(
        await queryService.countSearchExactMatchNoPunctuation('דָּוִד!'),
        2,
      );
      expect(await queryService.countSearchExactMatchNoPunctuation('!!!'), 0);
    });

    test('searchExactMatchNoPunctuationPage pages through results', () async {
      expect(
        await queryService.searchExactMatchNoPunctuationPage(
          'דָּוִד!',
          offset: 0,
          limit: 1,
        ),
        [ruth417],
      );
      expect(
        await queryService.searchExactMatchNoPunctuationPage(
          'דָּוִד!',
          offset: 1,
          limit: 1,
        ),
        [ruth422],
      );
      expect(
        await queryService.searchExactMatchNoPunctuationPage(
          'דָּוִד!',
          offset: 2,
          limit: 1,
        ),
        isEmpty,
      );
      expect(
        await queryService.searchExactMatchNoPunctuationPage(
          '!!!',
          offset: 0,
          limit: 1,
        ),
        isEmpty,
      );
    });

    test('getVersification counts verses per book and chapter', () async {
      expect(await queryService.getVersification(), {
        (1, 1): 2,
        (8, 4): 2,
        (43, 3): 1,
      });
    });

    test('getVerseInventory lists ordered verse numbers per chapter', () async {
      expect(await queryService.getVerseInventory(bookIds: {8, 43}), {
        (8, 4): [17, 22],
        (43, 3): [16],
      });
      expect(await queryService.getVerseInventory(bookIds: {43}), {
        (43, 3): [16],
      });
      expect(await queryService.getVerseInventory(bookIds: {}), isEmpty);
    });
  });

  test('getChapter and getWordForId preserve basic word parsing', () async {
    await _createTestDatabase(dbPath);
    final queryService = OriginalTextQueryService();

    final word = await queryService.getWordForId('w6');
    expect(word, isA<HebrewGreekWord>());
    expect(word?.reference, john316);
    expect(word?.text, 'λόγος');
  });
}
