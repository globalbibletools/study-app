import 'package:drift/drift.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/reading_plans/model.dart' show GoalType, dayString;
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';
import 'package:gbt/domains/reading_plans/reading_plan_read_models.dart';
import 'package:gbt/domains/reading_plans/verse_state_repository.dart';

class ReadingPlanQueryService {
  ReadingPlanQueryService(
    this._database, {
    required VerseInventoryProvider verseInventoryProvider,
  }) : _verseInventoryProvider = verseInventoryProvider;

  final ReadingPlanDatabase _database;
  final VerseInventoryProvider _verseInventoryProvider;

  Future<List<ReadingPlanSummary>> getPlanSummaries({DateTime? today}) async {
    final configs = await _loadConfigs();
    if (configs.isEmpty) return const [];

    return _summariesFor(configs, _dayOnly(today ?? DateTime.now()));
  }

  Future<ReadingPlanSummary?> getPlanSummary(
    int planId, {
    DateTime? today,
  }) async {
    final configs = await _loadConfigs(planId: planId);
    if (configs.isEmpty) return null;

    final summaries = await _summariesFor(
      configs,
      _dayOnly(today ?? DateTime.now()),
    );
    return summaries.firstOrNull;
  }

  Future<ReadingPlanConfig?> getPlanConfig(int planId) async {
    final configs = await _loadConfigs(planId: planId);
    return configs.firstOrNull;
  }

  Future<Map<int, DailyProgress>> getMonthDayProgress(
    int planId,
    DateTime month,
  ) async {
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 0);

    final rows =
        await (_database.select(_database.daySummaryTable)
              ..where(
                (t) =>
                    t.readingPlanId.equals(planId) &
                    t.rsDate.isBetweenValues(dayString(start), dayString(end)),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.rsDate)]))
            .get();

    return {
      for (final row in rows)
        DateTime.parse(row.rsDate).day: _dayProgressFromRow(row),
    };
  }

  Future<DayActivity> getDayActivity(int planId, DateTime day) async {
    final date = _dayOnly(day);
    final sessionRows = await _database
        .customSelect(
          'SELECT id, start_time, end_time, read_seconds, verses, is_manual '
          'FROM rs_session '
          'WHERE date(rs_date) = date(?) AND reading_plan_id = ? '
          'ORDER BY start_time, id',
          variables: [
            Variable<String>(date.toIso8601String()),
            Variable<int>(planId),
          ],
          readsFrom: {_database.readingSessionTable},
        )
        .get();
    if (sessionRows.isEmpty) {
      return DayActivity(day: date, sessions: const []);
    }

    final sessionIds = [for (final row in sessionRows) row.read<int>('id')];
    final logRows =
        await (_database.select(_database.sessionLogTable)
              ..where((t) => t.rsSessionId.isIn(sessionIds))
              ..orderBy([
                (t) => OrderingTerm.asc(t.rsSessionId),
                (t) => OrderingTerm.asc(t.bookId),
                (t) => OrderingTerm.asc(t.chapter),
                (t) => OrderingTerm.asc(t.verse),
              ]))
            .get();

    final logsBySession = <int, List<(int, int, int)>>{};
    for (final row in logRows) {
      (logsBySession[row.rsSessionId] ??= []).add((
        row.bookId,
        row.chapter,
        row.verse,
      ));
    }

    return DayActivity(
      day: date,
      sessions: [
        for (final row in sessionRows)
          SessionActivity(
            sessionId: row.read<int>('id'),
            startTime: DateTime.parse(row.read<String>('start_time')),
            endTime: row.readNullable<String>('end_time') == null
                ? null
                : DateTime.parse(row.read<String>('end_time')),
            readSeconds: row.read<int?>('read_seconds') ?? 0,
            verses: row.read<int?>('verses') ?? 0,
            isManual: row.read<int>('is_manual') == 1,
            ranges: _foldRanges(logsBySession[row.read<int>('id')] ?? const []),
          ),
      ],
    );
  }

  Future<SessionRuntime?> getSessionRuntime(int sessionId) async {
    final row =
        await (_database.select(_database.readingSessionTable)
              ..where((t) => t.id.equals(sessionId))
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return null;

    final planId = row.readingPlanId;
    final day = _dayOnly(DateTime.parse(row.rsDate));
    return SessionRuntime(
      sessionId: sessionId,
      planId: planId,
      sessionDay: day,
      sessionStartTime: DateTime.parse(row.startTime),
      sessionReadSeconds: row.readSeconds,
      dayProgress: await getDayProgress(planId, day),
    );
  }

  Future<Map<int, VerseReadState>> getVerseReadStates(
    int sessionId,
    int bookId,
    int chapter,
  ) async {
    final session = _database.readingSessionTable;
    final verseState = _database.verseStateTable;
    final log = _database.sessionLogTable;
    final rows =
        await (_database.selectOnly(verseState)
              ..addColumns([verseState.verse, verseState.readCount, log.id])
              ..join([
                innerJoin(
                  session,
                  session.readingPlanId.equalsExp(verseState.readingPlanId) &
                      session.id.equals(sessionId),
                ),
                leftOuterJoin(
                  log,
                  log.readingPlanId.equalsExp(verseState.readingPlanId) &
                      log.bookId.equalsExp(verseState.bookId) &
                      log.chapter.equalsExp(verseState.chapter) &
                      log.verse.equalsExp(verseState.verse) &
                      log.rsSessionId.equals(sessionId),
                ),
              ])
              ..where(
                verseState.bookId.equals(bookId) &
                    verseState.chapter.equals(chapter),
              ))
            .get();

    return {
      for (final row in rows)
        (row.read(verseState.verse) ?? 0): VerseReadState(
          readCount: row.read(verseState.readCount) ?? 0,
          readThisSession: row.read(log.id) != null,
        ),
    };
  }

  Future<DailyProgress> getDayProgress(int planId, DateTime date) async {
    final day = _dayOnly(date);
    final row =
        await (_database.select(_database.daySummaryTable)
              ..where(
                (t) =>
                    t.readingPlanId.equals(planId) &
                    t.rsDate.equals(dayString(day)),
              )
              ..limit(1))
            .getSingleOrNull();

    if (row == null) return DailyProgress.empty(day);
    return _dayProgressFromRow(row);
  }

  Future<List<ReadingPlanSummary>> _summariesFor(
    List<ReadingPlanConfig> configs,
    DateTime day,
  ) async {
    final planIds = [for (final config in configs) config.planId];
    final progressByPlan = await _loadBookProgress(configs);
    final resumes = await _resumeReferences(planIds);
    final summaryRows =
        await (_database.select(_database.daySummaryTable)..where(
              (t) =>
                  t.readingPlanId.isIn(planIds) &
                  t.rsDate.equals(dayString(day)),
            ))
            .get();
    final todayByPlan = {
      for (final row in summaryRows)
        row.readingPlanId: _dayProgressFromRow(row),
    };

    return [
      for (final config in configs)
        ReadingPlanSummary(
          config: config,
          progress: _progressFor(
            config,
            progressByPlan[config.planId] ?? const {},
            resumes[config.planId],
          ),
          today: todayByPlan[config.planId] ?? DailyProgress.empty(day),
        ),
    ];
  }

  Future<List<ReadingPlanConfig>> _loadConfigs({int? planId}) async {
    final planQuery = _database.select(_database.readingPlanTable);
    if (planId != null) {
      planQuery.where((t) => t.id.equals(planId));
    } else {
      planQuery.orderBy([
        (t) => OrderingTerm.desc(t.isBookmarked),
        (t) => OrderingTerm.desc(t.createdAt),
      ]);
    }
    final planRows = await planQuery.get();
    if (planRows.isEmpty) return const [];

    final planIds = [for (final row in planRows) row.id];
    final bookRows =
        await (_database.select(_database.readingPlanBookTable)
              ..where((t) => t.readingPlanId.isIn(planIds))
              ..orderBy([
                (t) => OrderingTerm.asc(t.readingPlanId),
                (t) => OrderingTerm.asc(t.ord),
              ]))
            .get();

    final booksByPlan = <int, List<int>>{};
    for (final row in bookRows) {
      (booksByPlan[row.readingPlanId] ??= []).add(row.bookId);
    }

    return [
      for (final row in planRows)
        ReadingPlanConfig(
          planId: row.id,
          planName: row.planName,
          isBookmarked: row.isBookmarked == 1,
          createdAt: DateTime.parse(row.createdAt),
          dailyGoal: DailyGoal(
            GoalType.fromStorage(row.goalType),
            row.goalValue,
          ),
          bookIds: booksByPlan[row.id] ?? const [],
        ),
    ];
  }

  Future<Map<int, Map<int, BookProgress>>> _loadBookProgress(
    List<ReadingPlanConfig> configs,
  ) async {
    if (configs.isEmpty) return const {};

    final bookIds = <int>{for (final config in configs) ...config.bookIds};
    final expectedTotals = <int, int>{};
    if (bookIds.isNotEmpty) {
      final inventory = await _verseInventoryProvider(bookIds);
      inventory.forEach((key, verses) {
        final bookId = key.$1;
        expectedTotals[bookId] = (expectedTotals[bookId] ?? 0) + verses.length;
      });
    }

    final planIds = [for (final config in configs) config.planId];
    final verseState = _database.verseStateTable;
    final versesRead = countAll(
      filter: verseState.readCount.isBiggerThanValue(0),
    );
    final readRows =
        await (_database.selectOnly(verseState)
              ..addColumns([
                verseState.readingPlanId,
                verseState.bookId,
                versesRead,
              ])
              ..where(verseState.readingPlanId.isIn(planIds))
              ..groupBy([verseState.readingPlanId, verseState.bookId]))
            .get();

    final readCounts = <(int, int), int>{};
    for (final row in readRows) {
      readCounts[(
            row.read(verseState.readingPlanId) ?? 0,
            row.read(verseState.bookId) ?? 0,
          )] =
          row.read(versesRead) ?? 0;
    }

    return {
      for (final config in configs)
        config.planId: {
          for (final bookId in config.bookIds)
            bookId: BookProgress(
              bookId: bookId,
              totalVerses: expectedTotals[bookId] ?? 0,
              versesRead: readCounts[(config.planId, bookId)] ?? 0,
            ),
        },
    };
  }

  Future<Map<int, Reference>> _resumeReferences(List<int> planIds) async {
    if (planIds.isEmpty) return const {};

    final placeholders = List.filled(planIds.length, '?').join(', ');
    final rows = await _database
        .customSelect(
          'WITH last_read AS ('
          '  SELECT l.reading_plan_id AS reading_plan_id, '
          '         l.book_id AS book_id, l.chapter AS chapter, '
          '         l.verse AS verse, b.ord AS ord, '
          '         ROW_NUMBER() OVER ('
          '           PARTITION BY l.reading_plan_id '
          '           ORDER BY l.date_time DESC, l.id DESC'
          '         ) AS rn '
          '  FROM rs_log l '
          '  JOIN reading_plan_book b '
          '    ON b.reading_plan_id = l.reading_plan_id '
          '   AND b.book_id = l.book_id '
          '  WHERE l.reading_plan_id IN ($placeholders)'
          '), candidates AS ('
          '  SELECT b.reading_plan_id AS reading_plan_id, '
          '         v.book_id AS book_id, v.chapter AS chapter, '
          '         v.verse AS verse, '
          '         ROW_NUMBER() OVER ('
          '           PARTITION BY b.reading_plan_id '
          '           ORDER BY b.ord, v.chapter, v.verse'
          '         ) AS rn '
          '  FROM reading_plan_book b '
          '  JOIN rs_verse_state v '
          '    ON v.reading_plan_id = b.reading_plan_id '
          '   AND v.book_id = b.book_id '
          '  LEFT JOIN last_read lr '
          '    ON lr.reading_plan_id = b.reading_plan_id '
          '   AND lr.rn = 1 '
          '  WHERE b.reading_plan_id IN ($placeholders) '
          '    AND ('
          '      lr.reading_plan_id IS NULL '
          '      OR b.ord > lr.ord '
          '      OR ('
          '        b.ord = lr.ord '
          '        AND ('
          '          v.chapter > lr.chapter '
          '          OR ('
          '            v.chapter = lr.chapter '
          '            AND v.verse > lr.verse'
          '          )'
          '        )'
          '      )'
          '    )'
          ') '
          'SELECT reading_plan_id, book_id, chapter, verse '
          'FROM candidates WHERE rn = 1',
          variables: [
            for (final id in planIds) Variable<int>(id),
            for (final id in planIds) Variable<int>(id),
          ],
          readsFrom: {
            _database.sessionLogTable,
            _database.readingPlanBookTable,
            _database.verseStateTable,
          },
        )
        .get();

    return {
      for (final row in rows)
        row.read<int>('reading_plan_id'): Reference(
          bookId: row.read<int>('book_id'),
          chapter: row.read<int>('chapter'),
          verse: row.read<int>('verse'),
        ),
    };
  }

  ReadingPlanProgress _progressFor(
    ReadingPlanConfig config,
    Map<int, BookProgress> bookProgress,
    Reference? resumePosition,
  ) {
    return ReadingPlanProgress(
      planId: config.planId,
      bookProgress: {
        for (final bookId in config.bookIds)
          bookId:
              bookProgress[bookId] ??
              BookProgress(bookId: bookId, totalVerses: 0, versesRead: 0),
      },
      resumePosition: resumePosition,
    );
  }

  static List<VerseRange> _foldRanges(List<(int, int, int)> logs) {
    final ranges = <VerseRange>[];
    int? bookId;
    int? chapter;
    var fromVerse = 0;
    var toVerse = 0;
    var hasRange = false;

    void flush() {
      if (!hasRange) return;
      ranges.add(VerseRange(bookId!, chapter!, fromVerse, toVerse));
      hasRange = false;
    }

    for (final (logBookId, logChapter, verse) in logs) {
      if (!hasRange ||
          bookId != logBookId ||
          chapter != logChapter ||
          verse - toVerse > 1) {
        flush();
        bookId = logBookId;
        chapter = logChapter;
        fromVerse = verse;
        toVerse = verse;
        hasRange = true;
      } else {
        toVerse = verse;
      }
    }
    flush();

    return ranges;
  }

  static DailyProgress _dayProgressFromRow(DaySummaryRow row) {
    final date = DateTime.parse(row.rsDate);
    return DailyProgress(
      day: _dayOnly(date),
      seconds: row.rsSeconds,
      verses: row.rsVerses,
      goalReached: row.goalReached == 1,
      goal: dailyGoalFromStored(row.goalType, row.goalValue),
    );
  }

  static DateTime _dayOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}
