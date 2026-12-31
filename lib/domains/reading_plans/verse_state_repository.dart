import 'package:drift/drift.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';

typedef VerseInventoryProvider =
    Future<Map<(int, int), List<int>>> Function(Set<int> bookIds);

VerseInventoryProvider verseInventoryProviderFor(BibleNavigation navigation) {
  return (bookIds) async {
    final inventory = <(int, int), List<int>>{};
    for (final bookId in bookIds) {
      for (
        var chapter = 1;
        chapter <= navigation.getChapterCount(bookId);
        chapter++
      ) {
        final verses = navigation.getVerseNumbers(bookId, chapter);
        if (verses.isEmpty) continue;
        inventory[(bookId, chapter)] = verses;
      }
    }
    return inventory;
  };
}

class VerseStateRepository {
  VerseStateRepository(
    this._database, {
    required void Function() ensureNotClosed,
    required VerseInventoryProvider verseInventoryProvider,
  }) : _ensureNotClosed = ensureNotClosed,
       _verseInventoryProvider = verseInventoryProvider;

  final ReadingPlanDatabase _database;
  final void Function() _ensureNotClosed;
  final VerseInventoryProvider _verseInventoryProvider;

  Future<void> markRead(
    int readingPlanId,
    int bookId,
    int chapter,
    int verse, {
    DateTime? timestamp,
  }) async {
    _ensureNotClosed();
    await _database.customUpdate(
      'UPDATE rs_verse_state '
      'SET read_count = read_count + 1, last_read = ? '
      'WHERE reading_plan_id = ? AND book_id = ? AND chapter = ? AND verse = ?',
      variables: [
        Variable<String>((timestamp ?? DateTime.now()).toIso8601String()),
        Variable<int>(readingPlanId),
        Variable<int>(bookId),
        Variable<int>(chapter),
        Variable<int>(verse),
      ],
      updates: {_database.verseStateTable},
      updateKind: UpdateKind.update,
    );
  }

  Future<void> unmarkRead(
    int readingPlanId,
    int bookId,
    int chapter,
    int verse,
  ) async {
    _ensureNotClosed();
    await _database.customUpdate(
      'UPDATE rs_verse_state '
      'SET read_count = MAX(read_count - 1, 0), '
      '    last_read = CASE WHEN read_count <= 1 THEN NULL ELSE last_read END '
      'WHERE reading_plan_id = ? AND book_id = ? AND chapter = ? AND verse = ?',
      variables: [
        Variable<int>(readingPlanId),
        Variable<int>(bookId),
        Variable<int>(chapter),
        Variable<int>(verse),
      ],
      updates: {_database.verseStateTable},
      updateKind: UpdateKind.update,
    );
  }

  Future<int> deleteForPlanId(int readingPlanId) async {
    _ensureNotClosed();
    return (_database.delete(
      _database.verseStateTable,
    )..where((t) => t.readingPlanId.equals(readingPlanId))).go();
  }

  Future<int> deleteAll() async {
    _ensureNotClosed();
    return _database.delete(_database.verseStateTable).go();
  }

  Future<void> backfillFromLog() async {
    _ensureNotClosed();
    await _database.customInsert(
      'INSERT OR REPLACE INTO rs_verse_state '
      '(reading_plan_id, book_id, chapter, verse, read_count, last_read) '
      'SELECT reading_plan_id, book_id, chapter, verse, '
      '       COUNT(*), MAX(date_time) '
      'FROM rs_log '
      'GROUP BY reading_plan_id, book_id, chapter, verse',
      updates: {_database.verseStateTable},
    );
  }

  Future<void> materializeAll() async {
    _ensureNotClosed();
    final plans = await _database
        .select(_database.readingPlanTable)
        .map((row) => row.id)
        .get();
    for (final planId in plans) {
      await materialize(planId);
    }
  }

  Future<void> materialize(int planId, {Set<int>? bookIds}) async {
    _ensureNotClosed();
    final planBookIds =
        await (_database.select(_database.readingPlanBookTable)
              ..where((t) => t.readingPlanId.equals(planId)))
            .map((row) => row.bookId)
            .get();
    final targetBookIds = bookIds == null
        ? planBookIds.toSet()
        : planBookIds.toSet().intersection(bookIds);
    if (targetBookIds.isEmpty) return;

    final inventory = await _verseInventoryProvider(targetBookIds);
    if (inventory.isEmpty) return;

    await _database.batch((batch) {
      for (final entry in inventory.entries) {
        final (bookId, chapter) = entry.key;
        for (final verse in entry.value) {
          batch.insert(
            _database.verseStateTable,
            VerseStateTableCompanion(
              readingPlanId: Value(planId),
              bookId: Value(bookId),
              chapter: Value(chapter),
              verse: Value(verse),
              readCount: const Value(0),
              lastRead: const Value(null),
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
      }
    });
  }

  Future<int?> getReadCount(
    int readingPlanId,
    int bookId,
    int chapter,
    int verse,
  ) async {
    _ensureNotClosed();
    final row =
        await (_database.select(_database.verseStateTable)
              ..where(
                (t) =>
                    t.readingPlanId.equals(readingPlanId) &
                    t.bookId.equals(bookId) &
                    t.chapter.equals(chapter) &
                    t.verse.equals(verse),
              )
              ..limit(1))
            .getSingleOrNull();
    return row?.readCount;
  }

  Future<Map<int, BookStats>> getBookStats(int readingPlanId) async {
    _ensureNotClosed();
    final rows = await _database
        .customSelect(
          'SELECT v.book_id AS book_id, '
          '       COUNT(*) AS total_verses, '
          '       SUM(CASE WHEN v.read_count > 0 THEN 1 ELSE 0 END) AS verses_read, '
          '       MAX(v.last_read) AS last_read, '
          '       (SELECT v2.chapter '
          '        FROM rs_verse_state v2 '
          '        WHERE v2.reading_plan_id = v.reading_plan_id '
          '          AND v2.book_id = v.book_id '
          '          AND v2.read_count = 0 '
          '        ORDER BY v2.chapter, v2.verse '
          '        LIMIT 1) AS resume_chapter, '
          '       (SELECT v2.verse '
          '        FROM rs_verse_state v2 '
          '        WHERE v2.reading_plan_id = v.reading_plan_id '
          '          AND v2.book_id = v.book_id '
          '          AND v2.read_count = 0 '
          '        ORDER BY v2.chapter, v2.verse '
          '        LIMIT 1) AS resume_verse '
          'FROM rs_verse_state v '
          'JOIN reading_plan_book b '
          '  ON b.reading_plan_id = v.reading_plan_id '
          ' AND b.book_id = v.book_id '
          'WHERE v.reading_plan_id = ? '
          'GROUP BY v.book_id',
          variables: [Variable<int>(readingPlanId)],
          readsFrom: {
            _database.verseStateTable,
            _database.readingPlanBookTable,
          },
        )
        .get();

    return {
      for (final row in rows)
        row.read<int>('book_id'): BookStats(
          bookId: row.read<int>('book_id'),
          totalVerses: row.read<int>('total_verses'),
          versesRead: row.read<int?>('verses_read') ?? 0,
          lastRead: row.read<String?>('last_read') != null
              ? DateTime.parse(row.read<String>('last_read'))
              : null,
          resumePosition: row.read<int?>('resume_chapter') == null
              ? null
              : Reference(
                  bookId: row.read<int>('book_id'),
                  chapter: row.read<int>('resume_chapter'),
                  verse: row.read<int>('resume_verse'),
                ),
        ),
    };
  }

  Future<bool> isBookComplete(int readingPlanId, int bookId) async {
    _ensureNotClosed();
    final row = await _database
        .customSelect(
          'SELECT COUNT(*) AS total_verses, '
          '       SUM(CASE WHEN read_count > 0 THEN 1 ELSE 0 END) AS read_verses '
          'FROM rs_verse_state v '
          'WHERE v.reading_plan_id = ? AND v.book_id = ?',
          variables: [Variable<int>(readingPlanId), Variable<int>(bookId)],
          readsFrom: {_database.verseStateTable},
        )
        .getSingle();

    final total = row.read<int?>('total_verses') ?? 0;
    final read = row.read<int?>('read_verses') ?? 0;
    return total > 0 && read == total;
  }
}

class BookStats {
  const BookStats({
    required this.bookId,
    required this.totalVerses,
    required this.versesRead,
    required this.lastRead,
    this.resumePosition,
  });

  final int bookId;
  final int totalVerses;
  final int versesRead;
  final DateTime? lastRead;
  final Reference? resumePosition;

  bool get isComplete => totalVerses > 0 && versesRead == totalVerses;
}
