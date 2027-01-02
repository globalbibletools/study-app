import 'package:drift/drift.dart';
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
    required VerseInventoryProvider verseInventoryProvider,
  }) : _verseInventoryProvider = verseInventoryProvider;

  final ReadingPlanDatabase _database;
  final VerseInventoryProvider _verseInventoryProvider;

  Future<void> markRead(
    int readingPlanId,
    int bookId,
    int chapter,
    int verse, {
    DateTime? timestamp,
  }) async {
    final row = await _rowFor(readingPlanId, bookId, chapter, verse);
    if (row == null) return;

    await (_database.update(
      _database.verseStateTable,
    )..where(_matches(readingPlanId, bookId, chapter, verse))).write(
      VerseStateTableCompanion(
        readCount: Value(row.readCount + 1),
        lastRead: Value((timestamp ?? DateTime.now()).toIso8601String()),
      ),
    );
  }

  Future<void> unmarkRead(
    int readingPlanId,
    int bookId,
    int chapter,
    int verse,
  ) async {
    final row = await _rowFor(readingPlanId, bookId, chapter, verse);
    if (row == null) return;

    await (_database.update(
      _database.verseStateTable,
    )..where(_matches(readingPlanId, bookId, chapter, verse))).write(
      VerseStateTableCompanion(
        readCount: Value(row.readCount > 1 ? row.readCount - 1 : 0),
        lastRead: Value(row.readCount <= 1 ? null : row.lastRead),
      ),
    );
  }

  Future<int> deleteForPlanId(int readingPlanId) async {
    return (_database.delete(
      _database.verseStateTable,
    )..where((t) => t.readingPlanId.equals(readingPlanId))).go();
  }

  Future<int> deleteAll() async {
    return _database.delete(_database.verseStateTable).go();
  }

  Future<void> backfillFromLog() async {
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
    final plans = await _database
        .select(_database.readingPlanTable)
        .map((row) => row.id)
        .get();
    for (final planId in plans) {
      await materialize(planId);
    }
  }

  Future<void> materialize(int planId, {Set<int>? bookIds}) async {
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
    final row = await _rowFor(readingPlanId, bookId, chapter, verse);
    return row?.readCount;
  }

  Future<bool> isBookComplete(int readingPlanId, int bookId) async {
    final table = _database.verseStateTable;
    final total = countAll();
    final read = countAll(filter: table.readCount.isBiggerThanValue(0));
    final row =
        await (_database.selectOnly(table)
              ..addColumns([total, read])
              ..where(
                table.readingPlanId.equals(readingPlanId) &
                    table.bookId.equals(bookId),
              ))
            .getSingle();

    final totalVerses = row.read(total) ?? 0;
    final readVerses = row.read(read) ?? 0;
    return totalVerses > 0 && readVerses == totalVerses;
  }

  Future<VerseStateRow?> _rowFor(
    int readingPlanId,
    int bookId,
    int chapter,
    int verse,
  ) {
    return (_database.select(_database.verseStateTable)
          ..where(_matches(readingPlanId, bookId, chapter, verse))
          ..limit(1))
        .getSingleOrNull();
  }

  Expression<bool> Function($VerseStateTableTable) _matches(
    int readingPlanId,
    int bookId,
    int chapter,
    int verse,
  ) {
    return (table) =>
        table.readingPlanId.equals(readingPlanId) &
        table.bookId.equals(bookId) &
        table.chapter.equals(chapter) &
        table.verse.equals(verse);
  }
}
