import 'package:drift/drift.dart';
import 'package:gbt/domains/reading_plans/backup_rows.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';

class SessionRepository {
  SessionRepository(this._database, {required void Function() ensureNotClosed})
    : _ensureNotClosed = ensureNotClosed;

  final ReadingPlanDatabase _database;
  final void Function() _ensureNotClosed;

  Future<Session> commit(Session session) async {
    _ensureNotClosed();
    final table = _database.readingSessionTable;
    final companion = ReadingSessionTableCompanion(
      rsDate: Value(session.rsDate.toIso8601String()),
      startTime: Value(session.startTime.toIso8601String()),
      endTime: Value(session.endTime?.toIso8601String()),
      readSeconds: Value(session.readSeconds),
      verses: Value(session.verses),
      readingPlanId: Value(session.readingPlanId),
      isManual: Value(session.isManual ? 1 : 0),
    );
    if (session.id == null) {
      final id = await _database.into(table).insert(companion);
      return session.copyWith(id: id);
    }

    await (_database.update(
      table,
    )..where((t) => t.id.equals(session.id!))).write(companion);
    return session;
  }

  Future<List<Map<String, Object?>>> exportAll() async {
    _ensureNotClosed();
    final rows = await (_database.select(
      _database.readingSessionTable,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    return [
      for (final row in rows)
        {
          'id': row.id,
          'rs_date': row.rsDate,
          'start_time': row.startTime,
          'end_time': row.endTime,
          'read_seconds': row.readSeconds,
          'verses': row.verses,
          'reading_plan_id': row.readingPlanId,
          'is_manual': row.isManual,
        },
    ];
  }

  static const _sessionColumns = [
    'id',
    'rs_date',
    'start_time',
    'end_time',
    'read_seconds',
    'verses',
    'reading_plan_id',
    'is_manual',
  ];

  Future<void> importAll(Object? rows) async {
    _ensureNotClosed();
    final sessionRows = parseBackupRows(rows, 'rs_session');

    await _database.delete(_database.readingSessionTable).go();

    await _database.batch((batch) {
      for (final row in sessionRows) {
        final picked = pickBackupColumns(row, _sessionColumns);
        batch.insert(
          _database.readingSessionTable,
          ReadingSessionTableCompanion(
            id: _optionalInt(picked, 'id'),
            rsDate: _requiredText(picked, 'rs_date'),
            startTime: _requiredText(picked, 'start_time'),
            endTime: _optionalText(picked, 'end_time'),
            readSeconds: Value(_readSecondsFor(picked)),
            verses: _requiredInt(picked, 'verses'),
            readingPlanId: _requiredInt(picked, 'reading_plan_id'),
            isManual: Value(_intValue(picked['is_manual']) ?? 0),
          ),
        );
      }
    });
  }

  Future<int> delete(int id) async {
    _ensureNotClosed();
    return (_database.delete(
      _database.readingSessionTable,
    )..where((t) => t.id.equals(id))).go();
  }

  Future<int> deleteForPlanId(int readingPlanId) async {
    _ensureNotClosed();
    return (_database.delete(
      _database.readingSessionTable,
    )..where((t) => t.readingPlanId.equals(readingPlanId))).go();
  }

  Future<Session?> getById(int id) async {
    _ensureNotClosed();
    final row =
        await (_database.select(_database.readingSessionTable)
              ..where((t) => t.id.equals(id))
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _mapSession(row);
  }

  Future<List<Session>> listForDate(DateTime date, int readingPlanId) async {
    _ensureNotClosed();
    final rows = await _database
        .customSelect(
          'SELECT * FROM rs_session '
          'WHERE date(rs_date) = date(?) AND reading_plan_id = ? '
          'ORDER BY start_time, id',
          variables: [
            Variable<String>(date.toIso8601String()),
            Variable<int>(readingPlanId),
          ],
          readsFrom: {_database.readingSessionTable},
        )
        .get();

    return [
      for (final row in rows)
        Session.fromMap(Map<String, Object?>.from(row.data)),
    ];
  }

  Future<int> countForDate(DateTime date, int readingPlanId) async {
    _ensureNotClosed();
    final row = await _database
        .customSelect(
          'SELECT COUNT(*) AS session_count FROM rs_session '
          'WHERE date(rs_date) = date(?) AND reading_plan_id = ?',
          variables: [
            Variable<String>(date.toIso8601String()),
            Variable<int>(readingPlanId),
          ],
          readsFrom: {_database.readingSessionTable},
        )
        .getSingle();

    return row.read<int>('session_count');
  }

  Session _mapSession(ReadingSessionRow row) {
    return Session(
      id: row.id,
      rsDate: DateTime.parse(row.rsDate),
      startTime: DateTime.parse(row.startTime),
      endTime: row.endTime == null ? null : DateTime.parse(row.endTime!),
      readSeconds: row.readSeconds,
      verses: row.verses,
      readingPlanId: row.readingPlanId,
      isManual: row.isManual == 1,
    );
  }
}

class Session {
  const Session({
    this.id,
    required this.rsDate,
    required this.startTime,
    this.endTime,
    this.readSeconds = 0,
    required this.verses,
    required this.readingPlanId,
    this.isManual = false,
  });

  final int? id;
  final DateTime rsDate;
  final DateTime startTime;
  final DateTime? endTime;
  final int readSeconds;
  final int verses;
  final int readingPlanId;
  final bool isManual;

  static const _undefined = Object();

  Session copyWith({
    Object? id = _undefined,
    DateTime? rsDate,
    DateTime? startTime,
    Object? endTime = _undefined,
    int? readSeconds,
    int? verses,
    int? readingPlanId,
    bool? isManual,
  }) {
    return Session(
      id: id == _undefined ? this.id : id as int?,
      rsDate: rsDate ?? this.rsDate,
      startTime: startTime ?? this.startTime,
      endTime: endTime == _undefined ? this.endTime : endTime as DateTime?,
      readSeconds: readSeconds ?? this.readSeconds,
      verses: verses ?? this.verses,
      readingPlanId: readingPlanId ?? this.readingPlanId,
      isManual: isManual ?? this.isManual,
    );
  }

  factory Session.fromMap(Map<String, Object?> map) {
    return Session(
      id: map['id'] as int?,
      rsDate: DateTime.parse(map['rs_date'] as String),
      startTime: DateTime.parse(map['start_time'] as String),
      endTime: map['end_time'] != null
          ? DateTime.parse(map['end_time'] as String)
          : null,
      readSeconds: map['read_seconds'] as int? ?? 0,
      verses: map['verses'] as int,
      readingPlanId: map['reading_plan_id'] as int,
      isManual: map['is_manual'] == 1,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'rs_date': rsDate.toIso8601String(),
      'start_time': startTime.toIso8601String(),
      'end_time': endTime?.toIso8601String(),
      'read_seconds': readSeconds,
      'verses': verses,
      'reading_plan_id': readingPlanId,
      'is_manual': isManual ? 1 : 0,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is Session &&
        other.id == id &&
        other.rsDate == rsDate &&
        other.startTime == startTime &&
        other.endTime == endTime &&
        other.readSeconds == readSeconds &&
        other.verses == verses &&
        other.readingPlanId == readingPlanId &&
        other.isManual == isManual;
  }

  @override
  int get hashCode => Object.hash(
    id,
    rsDate,
    startTime,
    endTime,
    readSeconds,
    verses,
    readingPlanId,
    isManual,
  );
}

int _readSecondsFor(Map<String, Object?> row) {
  final stored = _intValue(row['read_seconds']);
  if (stored != null) return stored;

  final start = _parseTimestamp(row['start_time']);
  final end = _parseTimestamp(row['end_time']);
  if (start == null || end == null) return 0;

  final seconds = end.difference(start).inSeconds;
  return seconds < 0 ? 0 : seconds;
}

int? _intValue(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

DateTime? _parseTimestamp(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}

Value<int> _optionalInt(Map<String, Object?> row, String key) {
  if (!row.containsKey(key) || row[key] == null) return const Value.absent();
  return Value(_intValue(row[key])!);
}

Value<int> _requiredInt(Map<String, Object?> row, String key) {
  return Value(_intValue(row[key])!);
}

Value<String> _requiredText(Map<String, Object?> row, String key) {
  return Value(row[key] as String);
}

Value<String?> _optionalText(Map<String, Object?> row, String key) {
  if (!row.containsKey(key)) return const Value.absent();
  return Value(row[key] as String?);
}
