import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';

@immutable
class ChapterWindowKey {
  const ChapterWindowKey({
    required this.sourceId,
    required this.bookId,
    required this.chapter,
  });

  final String sourceId;
  final int bookId;
  final int chapter;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChapterWindowKey &&
          runtimeType == other.runtimeType &&
          sourceId == other.sourceId &&
          bookId == other.bookId &&
          chapter == other.chapter;

  @override
  int get hashCode => Object.hash(sourceId, bookId, chapter);

  @override
  String toString() => 'ChapterWindowKey($sourceId, $bookId, $chapter)';
}

@immutable
class LoadedChapter<C> {
  const LoadedChapter({required this.key, required this.content});

  final ChapterWindowKey key;
  final C content;
}

enum WindowEdgeStatus { idle, loading, error }

@immutable
class WindowEdgeState {
  const WindowEdgeState._(this.status, {this.targetKey, this.error});

  const WindowEdgeState.idle() : this._(WindowEdgeStatus.idle);

  const WindowEdgeState.loading(ChapterWindowKey targetKey)
    : this._(WindowEdgeStatus.loading, targetKey: targetKey);

  const WindowEdgeState.error(ChapterWindowKey targetKey, Object error)
    : this._(WindowEdgeStatus.error, targetKey: targetKey, error: error);

  final WindowEdgeStatus status;
  final ChapterWindowKey? targetKey;
  final Object? error;

  bool get isIdle => status == WindowEdgeStatus.idle;
  bool get isLoading => status == WindowEdgeStatus.loading;
  bool get hasError => status == WindowEdgeStatus.error;
}

@immutable
class ChapterWindowScrollState {
  const ChapterWindowScrollState({required this.reference, this.fraction = 0});

  final Reference reference;
  final double fraction;

  ChapterIdentifier get chapter =>
      ChapterIdentifier(reference.bookId, reference.chapter);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChapterWindowScrollState &&
          runtimeType == other.runtimeType &&
          reference == other.reference &&
          fraction == other.fraction;

  @override
  int get hashCode => Object.hash(reference, fraction);

  @override
  String toString() => 'ChapterWindowScrollState($reference @ $fraction)';
}

enum _EdgeSide { leading, trailing }

class ChapterWindowViewModel<C> extends ChangeNotifier {
  ChapterWindowViewModel({
    required BibleNavigation bibleNavigation,
    required Future<C> Function(ChapterWindowKey key) load,
    required String initialSourceId,
    required Reference initialReference,
    ValueListenable<String>? sourceIdListenable,
    double initialFraction = 0,
    this.windowRadius = 2,
  }) : _bibleNavigation = bibleNavigation,
       _load = load,
       _sourceId = initialSourceId,
       _sourceIdListenable = sourceIdListenable,
       _scrollState = ChapterWindowScrollState(
         reference: initialReference,
         fraction: initialFraction.clamp(0.0, 1.0),
       ),
       _centerChapter = ChapterIdentifier(
         initialReference.bookId,
         initialReference.chapter,
       ) {
    _sourceIdListenable?.addListener(_onSourceChanged);
    _deriveDesiredWindow();
  }

  final BibleNavigation _bibleNavigation;
  final Future<C> Function(ChapterWindowKey key) _load;
  final ValueListenable<String>? _sourceIdListenable;
  final int windowRadius;
  final _queue = SerialQueue();

  final List<LoadedChapter<C>> _chapters = [];
  late final List<LoadedChapter<C>> _chaptersView = UnmodifiableListView(
    _chapters,
  );

  String _sourceId;
  ChapterWindowScrollState _scrollState;
  ChapterIdentifier _centerChapter;
  List<ChapterWindowKey> _desiredKeys = const [];
  WindowEdgeState _leadingState = const WindowEdgeState.idle();
  WindowEdgeState _trailingState = const WindowEdgeState.idle();
  int _leadingToken = 0;
  int _trailingToken = 0;
  int? _previousChapterOrdinal;
  int _direction = 0;
  int _windowGeneration = 0;
  bool _seedLoading = false;
  bool _disposed = false;

  String get sourceId => _sourceId;

  ChapterWindowScrollState get scrollState => _scrollState;

  List<LoadedChapter<C>> get chapters => _chaptersView;

  List<ChapterWindowKey> get windowChapters => [
    for (final chapter in _chapters) chapter.key,
  ];

  WindowEdgeState get leadingState => _leadingState;

  WindowEdgeState get trailingState => _trailingState;

  Future<void> get idle => _queue.idle;

  bool isLastChapter(int bookId, int chapter) {
    final next = _bibleNavigation.getNextChapter(
      ChapterIdentifier(bookId, chapter),
    );
    return next == null;
  }

  void updateScrollState(Reference reference, {double fraction = 0}) {
    if (_disposed) return;
    final next = ChapterWindowScrollState(
      reference: reference,
      fraction: fraction.clamp(0.0, 1.0),
    );
    final sameChapter =
        next.reference.bookId == _scrollState.reference.bookId &&
        next.reference.chapter == _scrollState.reference.chapter;
    _scrollState = next;
    if (sameChapter) return;
    _centerChapter = next.chapter;
    _deriveDesiredWindow();
  }

  void reload() {
    if (_disposed) return;
    _deriveDesiredWindow(force: true);
  }

  void _onSourceChanged() {
    if (_disposed) return;
    final next = _sourceIdListenable!.value;
    if (next == _sourceId) return;
    _sourceId = next;
    _deriveDesiredWindow(force: true);
  }

  void _deriveDesiredWindow({bool force = false}) {
    if (_disposed) return;

    final ids = _chaptersAround(_centerChapter, windowRadius);
    final nextDesired = [
      for (final id in ids)
        ChapterWindowKey(
          sourceId: _sourceId,
          bookId: id.bookId,
          chapter: id.chapter,
        ),
    ];

    if (!force && listEquals(nextDesired, _desiredKeys)) return;

    final previousOrdinal = _previousChapterOrdinal;
    final currentOrdinal = _chapterOrdinal(
      _centerChapter.bookId,
      _centerChapter.chapter,
    );
    _direction = previousOrdinal == null
        ? 0
        : currentOrdinal.compareTo(previousOrdinal);
    _previousChapterOrdinal = currentOrdinal;

    _windowGeneration++;
    _desiredKeys = List.unmodifiable(nextDesired);
    if (force) {
      _chapters.clear();
    } else {
      final desiredSet = nextDesired.toSet();
      _chapters.removeWhere((chapter) => !desiredSet.contains(chapter.key));
    }

    _leadingState = const WindowEdgeState.idle();
    _trailingState = const WindowEdgeState.idle();
    _leadingToken++;
    _trailingToken++;
    _seedLoading = false;
    _scheduleNextLoads();
    notifyListeners();
  }

  void _scheduleNextLoads() {
    if (_disposed) return;

    if (_chapters.isEmpty) {
      if (_desiredKeys.isEmpty || _seedLoading) return;
      final centerKey = ChapterWindowKey(
        sourceId: _sourceId,
        bookId: _centerChapter.bookId,
        chapter: _centerChapter.chapter,
      );
      final seedKey = _desiredKeys.contains(centerKey)
          ? centerKey
          : _desiredKeys[_desiredKeys.length ~/ 2];
      _seedLoading = true;
      _leadingState = WindowEdgeState.loading(seedKey);
      _trailingState = WindowEdgeState.loading(seedKey);
      _scheduleSeedLoad(seedKey, _windowGeneration);
      return;
    }

    final firstIndex = _desiredKeys.indexOf(_chapters.first.key);
    final lastIndex = _desiredKeys.indexOf(_chapters.last.key);
    if (firstIndex < 0 || lastIndex < 0) return;

    final leadingTarget = firstIndex > 0 ? _desiredKeys[firstIndex - 1] : null;
    final trailingTarget = lastIndex + 1 < _desiredKeys.length
        ? _desiredKeys[lastIndex + 1]
        : null;

    void scheduleLeading() {
      if (leadingTarget == null || !_leadingState.isIdle) return;
      _leadingState = WindowEdgeState.loading(leadingTarget);
      final token = ++_leadingToken;
      _scheduleEdgeLoad(
        leadingTarget,
        side: _EdgeSide.leading,
        token: token,
        generation: _windowGeneration,
      );
    }

    void scheduleTrailing() {
      if (trailingTarget == null || !_trailingState.isIdle) return;
      _trailingState = WindowEdgeState.loading(trailingTarget);
      final token = ++_trailingToken;
      _scheduleEdgeLoad(
        trailingTarget,
        side: _EdgeSide.trailing,
        token: token,
        generation: _windowGeneration,
      );
    }

    if (_direction >= 0) {
      scheduleTrailing();
      scheduleLeading();
    } else {
      scheduleLeading();
      scheduleTrailing();
    }
  }

  List<ChapterIdentifier> _chaptersAround(
    ChapterIdentifier center,
    int radius,
  ) {
    final before = <ChapterIdentifier>[];
    var cursor = center;
    for (var i = 0; i < radius; i++) {
      final previous = _bibleNavigation.getPreviousChapter(cursor);
      if (previous == null) break;
      before.add(previous);
      cursor = previous;
    }

    final after = <ChapterIdentifier>[];
    cursor = center;
    for (var i = 0; i < radius; i++) {
      final next = _bibleNavigation.getNextChapter(cursor);
      if (next == null) break;
      after.add(next);
      cursor = next;
    }

    return [...before.reversed, center, ...after];
  }

  int _chapterOrdinal(int bookId, int chapter) => bookId * 1000 + chapter;

  bool _edgeTokenCurrent(_EdgeSide side, int token) => side == _EdgeSide.leading
      ? token == _leadingToken
      : token == _trailingToken;

  bool _edgeLoadingTarget(_EdgeSide side, ChapterWindowKey key) {
    final state = side == _EdgeSide.leading ? _leadingState : _trailingState;
    return state.isLoading && state.targetKey == key;
  }

  void _setEdgeState(_EdgeSide side, WindowEdgeState state) {
    if (side == _EdgeSide.leading) {
      _leadingState = state;
    } else {
      _trailingState = state;
    }
  }

  void _scheduleSeedLoad(ChapterWindowKey key, int generation) {
    final future = _queue.run<void>(() async {
      if (_disposed || generation != _windowGeneration) return;

      LoadedChapter<C>? loaded;
      Object? error;
      try {
        final content = await _load(key);
        if (_disposed || generation != _windowGeneration) return;
        loaded = LoadedChapter(key: key, content: content);
      } catch (caught) {
        if (_disposed || generation != _windowGeneration) return;
        error = caught;
      }

      if (_disposed || generation != _windowGeneration) return;

      _seedLoading = false;
      if (error != null) {
        _leadingState = WindowEdgeState.error(key, error);
        _trailingState = const WindowEdgeState.idle();
        notifyListeners();
        return;
      }

      _chapters.add(loaded!);
      _leadingState = const WindowEdgeState.idle();
      _trailingState = const WindowEdgeState.idle();
      _scheduleNextLoads();
      notifyListeners();
    });
    unawaited(future.then((_) {}, onError: (_) {}));
  }

  void _scheduleEdgeLoad(
    ChapterWindowKey key, {
    required _EdgeSide side,
    required int token,
    required int generation,
  }) {
    final future = _queue.run<void>(() async {
      if (_disposed || generation != _windowGeneration) return;
      if (!_edgeTokenCurrent(side, token)) return;
      if (!_edgeLoadingTarget(side, key)) return;

      LoadedChapter<C>? loaded;
      Object? error;
      try {
        final content = await _load(key);
        if (_disposed || generation != _windowGeneration) return;
        if (!_edgeTokenCurrent(side, token)) return;
        loaded = LoadedChapter(key: key, content: content);
      } catch (caught) {
        if (_disposed || generation != _windowGeneration) return;
        if (!_edgeTokenCurrent(side, token)) return;
        error = caught;
      }

      if (_disposed || generation != _windowGeneration) return;
      if (!_edgeTokenCurrent(side, token)) return;

      if (error != null) {
        _setEdgeState(side, WindowEdgeState.error(key, error));
        notifyListeners();
        return;
      }

      if (side == _EdgeSide.leading) {
        _chapters.insert(0, loaded!);
      } else {
        _chapters.add(loaded!);
      }
      _setEdgeState(side, const WindowEdgeState.idle());
      _scheduleNextLoads();
      notifyListeners();
    });
    unawaited(future.then((_) {}, onError: (_) {}));
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _sourceIdListenable?.removeListener(_onSourceChanged);
    _chapters.clear();
    _desiredKeys = const [];
    _leadingToken++;
    _trailingToken++;
    _leadingState = const WindowEdgeState.idle();
    _trailingState = const WindowEdgeState.idle();
    unawaited(() async {
      await _queue.close();
      super.dispose();
    }());
  }
}
