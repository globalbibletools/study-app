import 'dart:async';

import 'package:gbt/domains/reading_plans/day_summary_repository.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';
import 'package:gbt/domains/reading_plans/reading_plan_repository.dart';
import 'package:gbt/domains/reading_plans/session_log_repository.dart';
import 'package:gbt/domains/reading_plans/session_repository.dart';
import 'package:gbt/domains/reading_plans/verse_state_repository.dart';

final Object _unitOfWorkZoneKey = Object();

class ReadingPlanUnitOfWork {
  ReadingPlanUnitOfWork._(ReadingPlanDatabase database)
    : _readingPlans = ReadingPlanRepository(database),
      _session = SessionRepository(database),
      _sessionLog = SessionLogRepository(database),
      _verseState = VerseStateRepository(
        database,
        verseInventoryProvider: database.verseInventoryProvider,
      ),
      _daySummary = DaySummaryRepository(database);

  final ReadingPlanRepository _readingPlans;
  final SessionRepository _session;
  final SessionLogRepository _sessionLog;
  final VerseStateRepository _verseState;
  final DaySummaryRepository _daySummary;

  bool _closed = false;

  ReadingPlanRepository get readingPlans {
    _ensureOpen();
    return _readingPlans;
  }

  SessionRepository get session {
    _ensureOpen();
    return _session;
  }

  SessionLogRepository get sessionLog {
    _ensureOpen();
    return _sessionLog;
  }

  VerseStateRepository get verseState {
    _ensureOpen();
    return _verseState;
  }

  DaySummaryRepository get daySummary {
    _ensureOpen();
    return _daySummary;
  }

  static Future<T> run<T>(
    ReadingPlanDatabase database,
    Future<T> Function(ReadingPlanUnitOfWork uow) action,
  ) async {
    if (identical(Zone.current[_unitOfWorkZoneKey], database)) {
      throw StateError('Reading plan units of work cannot be nested');
    }

    await database.executor.ensureOpen(database);
    return database.transaction(() async {
      final unitOfWork = ReadingPlanUnitOfWork._(database);
      return runZoned<Future<T>>(() async {
        try {
          return await action(unitOfWork);
        } finally {
          unitOfWork._close();
        }
      }, zoneValues: {_unitOfWorkZoneKey: database});
    });
  }

  void _close() {
    _closed = true;
  }

  void _ensureOpen() {
    if (_closed) {
      throw StateError('Reading plan unit of work is closed');
    }
  }
}
