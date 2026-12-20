part of 'reading_session_view_model.dart';

class ReadingSessionChapterViewModel extends ChangeNotifier {
  ReadingSessionChapterViewModel({
    required void Function(int verse, bool read) onToggleVerseRead,
  }) : _onToggleVerseRead = onToggleVerseRead;

  final void Function(int verse, bool read) _onToggleVerseRead;
  Map<int, VerseReadState> _states = const {};
  int _revision = 0;

  Map<int, VerseReadState> get states => _states;
  int get revision => _revision;

  void toggleVerseRead(int verse) {
    final read = !(_states[verse]?.readThisSession ?? false);
    _onToggleVerseRead(verse, read);
  }

  void _applyStates(Map<int, VerseReadState> states) {
    if (_sameVerseReadStates(_states, states)) return;
    _states = Map.unmodifiable(states);
    _revision++;
    notifyListeners();
  }

  void _clear({bool notify = true}) {
    if (_states.isEmpty) return;
    _states = const {};
    _revision++;
    if (notify) notifyListeners();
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
