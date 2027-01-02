part of 'reading_session_view_model.dart';

class ReadingSessionChapterViewModel extends ChangeNotifier {
  ReadingSessionChapterViewModel({
    required int bookId,
    required int chapter,
    required void Function(int verse, bool read) onToggleVerseRead,
  }) : _bookId = bookId,
       _chapter = chapter,
       _onToggleVerseRead = onToggleVerseRead;

  final _queries = getIt<ReadingPlanQueryService>();
  final int _bookId;
  final int _chapter;
  final void Function(int verse, bool read) _onToggleVerseRead;
  final _commands = SerialQueue();
  Map<int, VerseReadState> _states = const {};
  int _revision = 0;
  bool _disposed = false;

  Map<int, VerseReadState> get states => _states;
  int get revision => _revision;

  void toggleVerseRead(int verse) {
    final read = !(_states[verse]?.readThisSession ?? false);
    _onToggleVerseRead(verse, read);
  }

  Future<void> _refresh(int sessionId) async {
    try {
      await _commands.run(() async {
        final states = await _queries.getVerseReadStates(
          sessionId,
          _bookId,
          _chapter,
        );
        final unchanged =
            _states.length == states.length &&
            states.entries.every((entry) {
              final current = _states[entry.key];
              return current != null &&
                  current.readCount == entry.value.readCount &&
                  current.readThisSession == entry.value.readThisSession;
            });
        if (unchanged) return;
        _setState(() {
          _states = Map.unmodifiable(states);
          _revision++;
        });
      });
    } catch (error, stackTrace) {
      if (_commands.isClosed) return;
      log.error(
        'Failed to load verse read states for $_bookId:$_chapter',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  void _setState(VoidCallback fn) {
    if (_disposed) return;
    fn();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _states = const {};
    unawaited(() async {
      await _commands.close();

      super.dispose();
    }());
  }
}
