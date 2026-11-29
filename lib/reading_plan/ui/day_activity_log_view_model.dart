import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/reading_plan/data_access/reading_plan_queries.dart';
import 'package:gbt/reading_plan/data_access/reading_plan_read_models.dart';
import 'package:gbt/reading_plan/reading_plan_service.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';

class DayActivityLogViewModel extends ChangeNotifier {
  final _queries = getIt<ReadingPlanQueries>();
  final _planService = getIt<ReadingPlanService>();

  DayActivityLogViewModel._({required this.readingPlanId, required this.date});

  static Future<DayActivityLogViewModel> create({
    required int readingPlanId,
    required DateTime date,
  }) async {
    final viewModel = DayActivityLogViewModel._(
      readingPlanId: readingPlanId,
      date: date,
    );

    try {
      viewModel._activity = await viewModel._queries.getDayActivity(
        readingPlanId,
        date,
      );
    } catch (_) {
      viewModel.dispose();
      rethrow;
    }

    return viewModel;
  }

  final _commands = SerialQueue();

  Future<void> refresh() => _commands.runCoalesced('refresh', _refresh);

  Future<void> _refresh() async {
    final activity = await _queries.getDayActivity(readingPlanId, date);
    _setState(() {
      _activity = activity;
    });
  }

  Future<void> addManualSession({
    required double minutes,
    required int verses,
  }) {
    return _commands.run(() async {
      try {
        await _planService.addManualSession(
          readingPlanId: readingPlanId,
          date: date,
          minutes: minutes,
          verses: verses,
        );
        await _refresh();
      } catch (error, stackTrace) {
        log.error(
          'Failed to add manual reading session to plan $readingPlanId',
          error: error,
          stackTrace: stackTrace,
        );
        rethrow;
      }
    });
  }

  Future<void> deleteManualSession(int sessionId) {
    return _commands.runCoalesced('deleteSession:$sessionId', () async {
      try {
        await _planService.deleteManualSession(sessionId);
        await _refresh();
      } catch (error, stackTrace) {
        log.error(
          'Failed to delete manual reading session $sessionId',
          error: error,
          stackTrace: stackTrace,
        );
        rethrow;
      }
    });
  }

  final int readingPlanId;
  final DateTime date;

  late DayActivity _activity;
  List<SessionActivity> get sessions => _activity.sessions;

  double get totalMinutes => _activity.totalMinutes;

  int get totalVerses => _activity.totalVerses;

  double minutesFor(SessionActivity session) => session.minutes;

  List<VerseRange> referencesFor(SessionActivity session) => session.ranges;

  void _setState(VoidCallback fn) {
    if (_disposed) return;
    fn();
    notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    unawaited(() async {
      await _commands.close();

      super.dispose();
    }());
  }
}
