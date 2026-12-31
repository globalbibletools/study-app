import 'package:drift/drift.dart';
import 'package:gbt/domains/reading_plans/backup_rows.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';

class SessionLogRepository {
  SessionLogRepository(
    this._database, {
    required void Function() ensureNotClosed,
  }) : _ensureNotClosed = ensureNotClosed;

  final ReadingPlanDatabase _database;
  final void Function() _ensureNotClosed;

  Future<int> append(SessionLogEntry entry) async {
    _ensureNotClosed();
    return _database
        .into(_database.sessionLogTable)
        .insert(
          SessionLogTableCompanion(
            rsSessionId: Value(entry.sessionId),
            readingPlanId: Value(entry.readingPlanId),
            bookId: Value(entry.bookId),
            chapter: Value(entry.chapter),
            verse: Value(entry.verse),
            timestamp: Value(entry.dateTime.toIso8601String()),
          ),
        );
  }

  Future<List<Map<String, Object?>>> exportAll() async {
    _ensureNotClosed();
    final rows = await (_database.select(
      _database.sessionLogTable,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    return [
      for (final row in rows)
        {
          'id': row.id,
          'rs_session_id': row.rsSessionId,
          'reading_plan_id': row.readingPlanId,
          'book_id': row.bookId,
          'chapter': row.chapter,
          'verse': row.verse,
          'date_time': row.timestamp,
        },
    ];
  }

  static const _logColumns = [
    'id',
    'rs_session_id',
    'reading_plan_id',
    'book_id',
    'chapter',
    'verse',
    'date_time',
  ];

  Future<void> importAll(Object? rows) async {
    _ensureNotClosed();
    final logRows = parseBackupRows(rows, 'rs_log');

    await _database.delete(_database.sessionLogTable).go();

    await _database.batch((batch) {
      for (final row in logRows) {
        final picked = pickBackupColumns(row, _logColumns);
        batch.insert(
          _database.sessionLogTable,
          SessionLogTableCompanion(
            id: _optionalInt(picked, 'id'),
            rsSessionId: _requiredInt(picked, 'rs_session_id'),
            readingPlanId: _requiredInt(picked, 'reading_plan_id'),
            bookId: _requiredInt(picked, 'book_id'),
            chapter: _requiredInt(picked, 'chapter'),
            verse: _requiredInt(picked, 'verse'),
            timestamp: _requiredText(picked, 'date_time'),
          ),
        );
      }
    });
  }

  Future<int> remove(int id) async {
    _ensureNotClosed();
    return (_database.delete(
      _database.sessionLogTable,
    )..where((t) => t.id.equals(id))).go();
  }

  Future<int> deleteForPlanId(int readingPlanId) async {
    _ensureNotClosed();
    return (_database.delete(
      _database.sessionLogTable,
    )..where((t) => t.readingPlanId.equals(readingPlanId))).go();
  }

  Future<List<SessionLogEntry>> listForSession(int sessionId) async {
    _ensureNotClosed();
    final rows =
        await (_database.select(_database.sessionLogTable)
              ..where((t) => t.rsSessionId.equals(sessionId))
              ..orderBy([
                (t) => OrderingTerm.asc(t.bookId),
                (t) => OrderingTerm.asc(t.chapter),
                (t) => OrderingTerm.asc(t.verse),
              ]))
            .get();
    return [for (final row in rows) _mapLog(row)];
  }

  Future<SessionLogEntry?> getVerseLogForSession(
    int sessionId,
    int bookId,
    int chapter,
    int verse,
  ) async {
    _ensureNotClosed();
    final row =
        await (_database.select(_database.sessionLogTable)
              ..where(
                (t) =>
                    t.rsSessionId.equals(sessionId) &
                    t.bookId.equals(bookId) &
                    t.chapter.equals(chapter) &
                    t.verse.equals(verse),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.id)])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _mapLog(row);
  }

  SessionLogEntry _mapLog(SessionLogRow row) {
    return SessionLogEntry(
      id: row.id,
      sessionId: row.rsSessionId,
      readingPlanId: row.readingPlanId,
      bookId: row.bookId,
      chapter: row.chapter,
      verse: row.verse,
      dateTime: DateTime.parse(row.timestamp),
    );
  }
}

class SessionLogEntry {
  const SessionLogEntry({
    this.id,
    required this.sessionId,
    required this.readingPlanId,
    required this.bookId,
    required this.chapter,
    required this.verse,
    required this.dateTime,
  });

  final int? id;
  final int sessionId;
  final int readingPlanId;
  final int bookId;
  final int chapter;
  final int verse;
  final DateTime dateTime;

  factory SessionLogEntry.fromMap(Map<String, Object?> map) {
    return SessionLogEntry(
      id: map['id'] as int?,
      sessionId: map['rs_session_id'] as int,
      readingPlanId: map['reading_plan_id'] as int,
      bookId: map['book_id'] as int,
      chapter: map['chapter'] as int,
      verse: map['verse'] as int,
      dateTime: DateTime.parse(map['date_time'] as String),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'rs_session_id': sessionId,
      'reading_plan_id': readingPlanId,
      'book_id': bookId,
      'chapter': chapter,
      'verse': verse,
      'date_time': dateTime.toIso8601String(),
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is SessionLogEntry &&
        other.id == id &&
        other.sessionId == sessionId &&
        other.readingPlanId == readingPlanId &&
        other.bookId == bookId &&
        other.chapter == chapter &&
        other.verse == verse &&
        other.dateTime == dateTime;
  }

  @override
  int get hashCode => Object.hash(
    id,
    sessionId,
    readingPlanId,
    bookId,
    chapter,
    verse,
    dateTime,
  );
}

Value<int> _optionalInt(Map<String, Object?> row, String key) {
  if (!row.containsKey(key) || row[key] == null) return const Value.absent();
  return Value((row[key] as num).toInt());
}

Value<int> _requiredInt(Map<String, Object?> row, String key) {
  return Value((row[key] as num).toInt());
}

Value<String> _requiredText(Map<String, Object?> row, String key) {
  return Value(row[key] as String);
}
