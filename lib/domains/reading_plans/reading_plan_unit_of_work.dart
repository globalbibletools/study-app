import 'package:gbt/domains/reading_plans/day_summary_repository.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';
import 'package:gbt/domains/reading_plans/reading_plan_repository.dart';
import 'package:gbt/domains/reading_plans/session_log_repository.dart';
import 'package:gbt/domains/reading_plans/session_repository.dart';
import 'package:gbt/domains/reading_plans/verse_state_repository.dart';

class ReadingPlanUnitOfWork {
  ReadingPlanUnitOfWork(
    this.database, {
    required VerseInventoryProvider verseInventoryProvider,
  }) {
    readingPlans = ReadingPlanRepository(
      database,
      ensureNotClosed: _ensureNotClosed,
    );
    session = SessionRepository(database, ensureNotClosed: _ensureNotClosed);
    sessionLog = SessionLogRepository(
      database,
      ensureNotClosed: _ensureNotClosed,
    );
    verseState = VerseStateRepository(
      database,
      ensureNotClosed: _ensureNotClosed,
      verseInventoryProvider: verseInventoryProvider,
    );
    daySummary = DaySummaryRepository(
      database,
      ensureNotClosed: _ensureNotClosed,
    );
  }

  final ReadingPlanDatabase database;

  late final ReadingPlanRepository readingPlans;
  late final SessionRepository session;
  late final SessionLogRepository sessionLog;
  late final VerseStateRepository verseState;
  late final DaySummaryRepository daySummary;

  bool _closed = false;

  void close() {
    _closed = true;
  }

  void _ensureNotClosed() {
    if (_closed) {
      throw StateError('Reading plan unit of work is closed');
    }
  }
}
