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
  const ChapterWindowScrollState({required this.reference});

  final Reference reference;

  ChapterIdentifier get chapter =>
      ChapterIdentifier(reference.bookId, reference.chapter);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChapterWindowScrollState &&
          runtimeType == other.runtimeType &&
          reference == other.reference;

  @override
  int get hashCode => reference.hashCode;

  @override
  String toString() => 'ChapterWindowScrollState($reference)';
}

enum _EdgeSide { leading, trailing }

class ChapterWindowViewModel<C> extends ChangeNotifier {
  ChapterWindowViewModel({
    required BibleNavigation bibleNavigation,
    required Future<C> Function(ChapterWindowKey key) load,
    required String initialSourceId,
    required Reference initialReference,
    ValueListenable<String>? sourceIdListenable,
    this.windowRadius = 2,
  }) : _bibleNavigation = bibleNavigation,
       _load = load,
       _sourceId = initialSourceId,
       _sourceIdListenable = sourceIdListenable,
       _scrollState = ChapterWindowScrollState(reference: initialReference),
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
  WindowEdgeState _seedState = const WindowEdgeState.idle();
  WindowEdgeState _leadingState = const WindowEdgeState.idle();
  WindowEdgeState _trailingState = const WindowEdgeState.idle();
  final Map<ChapterWindowKey, Object> _failures = {};
  (int, int)? _previousCenter;
  int _direction = 0;
  int _windowGeneration = 0;
  bool _disposed = false;

  String get sourceId => _sourceId;

  ChapterWindowScrollState get scrollState => _scrollState;

  List<LoadedChapter<C>> get chapters => _chaptersView;

  WindowEdgeState get seedState => _seedState;

  WindowEdgeState get leadingState => _leadingState;

  WindowEdgeState get trailingState => _trailingState;

  Future<void> get idle => _queue.idle;

  bool isLastChapter(int bookId, int chapter) {
    final next = _bibleNavigation.getNextChapter(
      ChapterIdentifier(bookId, chapter),
    );
    return next == null;
  }

  void updateScrollState(Reference reference) {
    if (_disposed) return;
    if (!_isValidChapter(reference.bookId, reference.chapter)) return;
    final next = ChapterWindowScrollState(reference: reference);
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
    _failures.clear();
    _windowGeneration++;
    _seedState = const WindowEdgeState.idle();
    _leadingState = const WindowEdgeState.idle();
    _trailingState = const WindowEdgeState.idle();
    _scheduleLoadedRefresh(_windowGeneration);
    _scheduleNextLoads();
    notifyListeners();
  }

  void retry() {
    if (_disposed) return;
    if (!_seedState.hasError &&
        !_leadingState.hasError &&
        !_trailingState.hasError) {
      return;
    }
    _failures.clear();
    _windowGeneration++;
    _seedState = const WindowEdgeState.idle();
    _leadingState = const WindowEdgeState.idle();
    _trailingState = const WindowEdgeState.idle();
    _scheduleNextLoads();
    notifyListeners();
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

    final previousCenter = _previousCenter;
    final currentCenter = (_centerChapter.bookId, _centerChapter.chapter);
    _direction = previousCenter == null
        ? 0
        : _compareChapters(currentCenter, previousCenter);
    _previousCenter = currentCenter;

    _windowGeneration++;
    _desiredKeys = List.unmodifiable(nextDesired);
    if (force) {
      _chapters.clear();
      _failures.clear();
    } else {
      final desiredSet = nextDesired.toSet();
      _chapters.removeWhere((chapter) => !desiredSet.contains(chapter.key));
      _failures.removeWhere((key, _) => !desiredSet.contains(key));
    }

    _seedState = const WindowEdgeState.idle();
    _leadingState = const WindowEdgeState.idle();
    _trailingState = const WindowEdgeState.idle();
    _scheduleNextLoads();
    notifyListeners();
  }

  void _scheduleNextLoads() {
    if (_disposed) return;

    if (_chapters.isEmpty) {
      if (_desiredKeys.isEmpty || _seedState.isLoading) return;
      final centerKey = ChapterWindowKey(
        sourceId: _sourceId,
        bookId: _centerChapter.bookId,
        chapter: _centerChapter.chapter,
      );
      final seedKey = _desiredKeys.contains(centerKey)
          ? centerKey
          : _desiredKeys[_desiredKeys.length ~/ 2];
      final failure = _failures[seedKey];
      if (failure != null) {
        _seedState = WindowEdgeState.error(seedKey, failure);
        return;
      }
      _seedState = WindowEdgeState.loading(seedKey);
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
      final failure = _failures[leadingTarget];
      if (failure != null) {
        _leadingState = WindowEdgeState.error(leadingTarget, failure);
        return;
      }
      _leadingState = WindowEdgeState.loading(leadingTarget);
      _scheduleEdgeLoad(
        leadingTarget,
        side: _EdgeSide.leading,
        generation: _windowGeneration,
      );
    }

    void scheduleTrailing() {
      if (trailingTarget == null || !_trailingState.isIdle) return;
      final failure = _failures[trailingTarget];
      if (failure != null) {
        _trailingState = WindowEdgeState.error(trailingTarget, failure);
        return;
      }
      _trailingState = WindowEdgeState.loading(trailingTarget);
      _scheduleEdgeLoad(
        trailingTarget,
        side: _EdgeSide.trailing,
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

  bool _isValidChapter(int bookId, int chapter) {
    if (bookId < 1 || chapter < 1) return false;
    final count = _bibleNavigation.getChapterCount(bookId);
    return count > 0 && chapter <= count;
  }

  int _compareChapters((int, int) a, (int, int) b) {
    if (a.$1 != b.$1) return a.$1.compareTo(b.$1);
    return a.$2.compareTo(b.$2);
  }

  WindowEdgeState _edgeState(_EdgeSide side) =>
      side == _EdgeSide.leading ? _leadingState : _trailingState;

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

      if (error != null) {
        _failures[key] = error;
        _seedState = WindowEdgeState.error(key, error);
        notifyListeners();
        return;
      }

      _chapters.add(loaded!);
      _seedState = const WindowEdgeState.idle();
      _scheduleNextLoads();
      notifyListeners();
    });
    unawaited(future.then((_) {}, onError: (_) {}));
  }

  void _scheduleEdgeLoad(
    ChapterWindowKey key, {
    required _EdgeSide side,
    required int generation,
  }) {
    final future = _queue.run<void>(() async {
      if (_disposed || generation != _windowGeneration) return;
      final scheduled = _edgeState(side);
      if (!scheduled.isLoading || scheduled.targetKey != key) return;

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
      final current = _edgeState(side);
      if (!current.isLoading || current.targetKey != key) return;

      if (error != null) {
        _failures[key] = error;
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

  void _scheduleLoadedRefresh(int generation) {
    if (_chapters.isEmpty) return;
    final keys = [for (final chapter in _chapters) chapter.key];
    for (final key in keys) {
      final future = _queue.run<void>(() async {
        if (_disposed || generation != _windowGeneration) return;
        try {
          final content = await _load(key);
          if (_disposed || generation != _windowGeneration) return;
          final index = _chapters.indexWhere((chapter) => chapter.key == key);
          if (index < 0) return;
          _chapters[index] = LoadedChapter(key: key, content: content);
          notifyListeners();
        } catch (_) {
          if (_disposed || generation != _windowGeneration) return;
        }
      });
      unawaited(future.then((_) {}, onError: (_) {}));
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _sourceIdListenable?.removeListener(_onSourceChanged);
    _chapters.clear();
    _desiredKeys = const [];
    _failures.clear();
    _seedState = const WindowEdgeState.idle();
    _leadingState = const WindowEdgeState.idle();
    _trailingState = const WindowEdgeState.idle();
    // Keep the notifier undisposed until the serial queue drains so an
    // in-flight load can finish against a closed queue without notifying.
    unawaited(() async {
      await _queue.close();
      super.dispose();
    }());
  }
}
