part of 'reading_session_view_model.dart';

class ReadingSessionChapterViewModel extends ChangeNotifier {
  ReadingSessionChapterViewModel({
    required int bookId,
    required int chapter,
    required void Function(int verse, bool read) onToggleVerseRead,
  }) : _bookId = bookId,
       _chapter = chapter,
       _onToggleVerseRead = onToggleVerseRead;

  final _queries = getIt<ReadingPlanQueries>();
  final int _bookId;
  final int _chapter;
  final void Function(int verse, bool read) _onToggleVerseRead;
  Map<int, VerseReadState> _states = const {};
  int _revision = 0;
  int _loadToken = 0;
  bool _disposed = false;

  Map<int, VerseReadState> get states => _states;
  int get revision => _revision;

  void toggleVerseRead(int verse) {
    final read = !(_states[verse]?.readThisSession ?? false);
    _onToggleVerseRead(verse, read);
  }

  Future<bool> _refresh(int sessionId) async {
    final token = ++_loadToken;
    try {
      final states = await _queries.getVerseReadStates(
        sessionId,
        _bookId,
        _chapter,
      );
      if (_disposed || token != _loadToken) return false;
      _applyStates(states);
      return true;
    } catch (error, stackTrace) {
      if (!_disposed && token == _loadToken) {
        log.error(
          'Failed to load verse read states for $_bookId:$_chapter',
          error: error,
          stackTrace: stackTrace,
        );
      }
      return false;
    }
  }

  void _applyStates(Map<int, VerseReadState> states) {
    if (_sameVerseReadStates(_states, states)) return;
    _states = Map.unmodifiable(states);
    _revision++;
    notifyListeners();
  }

  void _clear({bool notify = true}) {
    _loadToken++;
    if (_states.isEmpty) return;
    _states = const {};
    _revision++;
    if (notify) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _loadToken++;
    _states = const {};
    _revision++;
    super.dispose();
  }
}

bool _sameVerseReadStates(
  Map<int, VerseReadState> a,
  Map<int, VerseReadState> b,
) {
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    final other = b[entry.key];
    if (other == null ||
        other.readCount != entry.value.readCount ||
        other.readThisSession != entry.value.readThisSession) {
      return false;
    }
  }
  return true;
}
