import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/cancellation.dart';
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

enum _LoadSlot { seed, leading, trailing }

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
       _scrollState = initialReference,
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
  Reference _scrollState;
  ChapterIdentifier _centerChapter;
  List<ChapterWindowKey> _desiredKeys = const [];
  WindowEdgeState _seedState = const WindowEdgeState.idle();
  WindowEdgeState _leadingState = const WindowEdgeState.idle();
  WindowEdgeState _trailingState = const WindowEdgeState.idle();
  final Map<ChapterWindowKey, Object> _failures = {};
  (int, int)? _previousCenter;
  int _direction = 0;
  CancellationToken _windowToken = CancellationToken();
  bool _disposed = false;

  String get sourceId => _sourceId;

  Reference get scrollState => _scrollState;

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
    final sameChapter =
        reference.bookId == _scrollState.bookId &&
        reference.chapter == _scrollState.chapter;
    _scrollState = reference;
    if (sameChapter) return;
    _centerChapter = ChapterIdentifier(reference.bookId, reference.chapter);
    _deriveDesiredWindow();
  }

  void reload() {
    if (_disposed) return;
    _restartLoads();
    _scheduleLoadedRefresh();
  }

  void retry() {
    if (_disposed) return;
    if (!_seedState.hasError &&
        !_leadingState.hasError &&
        !_trailingState.hasError) {
      return;
    }
    _restartLoads();
  }

  void _onSourceChanged() {
    if (_disposed) return;
    final next = _sourceIdListenable!.value;
    if (next == _sourceId) return;
    _sourceId = next;
    _deriveDesiredWindow(force: true);
  }

  void _restartLoads() {
    _failures.clear();
    _newWindowToken();
    _resetLoadStates();
    _scheduleNextLoads();
    notifyListeners();
  }

  void _newWindowToken() {
    _windowToken.cancel();
    _windowToken = CancellationToken();
  }

  void _resetLoadStates() {
    _seedState = const WindowEdgeState.idle();
    _leadingState = const WindowEdgeState.idle();
    _trailingState = const WindowEdgeState.idle();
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

    _newWindowToken();
    _desiredKeys = List.unmodifiable(nextDesired);
    if (force) {
      _chapters.clear();
      _failures.clear();
    } else {
      final desiredSet = nextDesired.toSet();
      _chapters.removeWhere((chapter) => !desiredSet.contains(chapter.key));
      _failures.removeWhere((key, _) => !desiredSet.contains(key));
    }

    _resetLoadStates();
    _scheduleNextLoads();
    notifyListeners();
  }

  void _scheduleNextLoads() {
    if (_disposed) return;

    if (_chapters.isEmpty) {
      if (_desiredKeys.isEmpty) return;
      final centerKey = ChapterWindowKey(
        sourceId: _sourceId,
        bookId: _centerChapter.bookId,
        chapter: _centerChapter.chapter,
      );
      final seedKey = _desiredKeys.contains(centerKey)
          ? centerKey
          : _desiredKeys[_desiredKeys.length ~/ 2];
      _scheduleSlotLoad(_LoadSlot.seed, seedKey);
      return;
    }

    final firstIndex = _desiredKeys.indexOf(_chapters.first.key);
    final lastIndex = _desiredKeys.indexOf(_chapters.last.key);
    if (firstIndex < 0 || lastIndex < 0) return;

    final leadingKey = firstIndex > 0 ? _desiredKeys[firstIndex - 1] : null;
    final trailingKey = lastIndex + 1 < _desiredKeys.length
        ? _desiredKeys[lastIndex + 1]
        : null;

    if (_direction >= 0) {
      _scheduleSlotLoad(_LoadSlot.trailing, trailingKey);
      _scheduleSlotLoad(_LoadSlot.leading, leadingKey);
    } else {
      _scheduleSlotLoad(_LoadSlot.leading, leadingKey);
      _scheduleSlotLoad(_LoadSlot.trailing, trailingKey);
    }
  }

  void _scheduleSlotLoad(_LoadSlot slot, ChapterWindowKey? key) {
    if (key == null || !_stateFor(slot).isIdle) return;
    final failure = _failures[key];
    if (failure != null) {
      _setStateFor(slot, WindowEdgeState.error(key, failure));
      return;
    }
    _setStateFor(slot, WindowEdgeState.loading(key));
    _scheduleLoad(key, slot);
  }

  void _scheduleLoad(ChapterWindowKey key, _LoadSlot slot) {
    final token = _windowToken;
    _enqueue(() async {
      final C content;
      try {
        content = await token.guard(_load(key));
      } on CancelledError {
        return;
      } catch (error) {
        if (_disposed) return;
        _failures[key] = error;
        _setStateFor(slot, WindowEdgeState.error(key, error));
        notifyListeners();
        return;
      }

      if (slot == _LoadSlot.leading) {
        _chapters.insert(0, LoadedChapter(key: key, content: content));
      } else {
        _chapters.add(LoadedChapter(key: key, content: content));
      }
      _setStateFor(slot, const WindowEdgeState.idle());
      _scheduleNextLoads();
      notifyListeners();
    });
  }

  void _scheduleLoadedRefresh() {
    final token = _windowToken;
    final keys = [for (final chapter in _chapters) chapter.key];
    for (final key in keys) {
      _enqueue(() async {
        final C content;
        try {
          content = await token.guard(_load(key));
        } catch (_) {
          return;
        }
        final index = _chapters.indexWhere((chapter) => chapter.key == key);
        if (index < 0) return;
        _chapters[index] = LoadedChapter(key: key, content: content);
        notifyListeners();
      });
    }
  }

  void _enqueue(Future<void> Function() action) {
    unawaited(_queue.run<void>(action).catchError((_) {}));
  }

  List<ChapterIdentifier> _chaptersAround(
    ChapterIdentifier center,
    int radius,
  ) {
    List<ChapterIdentifier> walk(
      ChapterIdentifier? Function(ChapterIdentifier) step,
    ) {
      final visited = <ChapterIdentifier>[];
      var cursor = center;
      for (var i = 0; i < radius; i++) {
        final next = step(cursor);
        if (next == null) break;
        visited.add(next);
        cursor = next;
      }
      return visited;
    }

    final before = walk(_bibleNavigation.getPreviousChapter);
    final after = walk(_bibleNavigation.getNextChapter);
    return [...before.reversed, center, ...after];
  }

  bool _isValidChapter(int bookId, int chapter) {
    if (bookId < 1 || chapter < 1) return false;
    final count = _bibleNavigation.getChapterCount(bookId);
    return count > 0 && chapter <= count;
  }

  int _compareChapters((int, int) a, (int, int) b) =>
      a.$1 == b.$1 ? a.$2.compareTo(b.$2) : a.$1.compareTo(b.$1);

  WindowEdgeState _stateFor(_LoadSlot slot) => switch (slot) {
    _LoadSlot.seed => _seedState,
    _LoadSlot.leading => _leadingState,
    _LoadSlot.trailing => _trailingState,
  };

  void _setStateFor(_LoadSlot slot, WindowEdgeState state) => switch (slot) {
    _LoadSlot.seed => _seedState = state,
    _LoadSlot.leading => _leadingState = state,
    _LoadSlot.trailing => _trailingState = state,
  };

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _sourceIdListenable?.removeListener(_onSourceChanged);
    _windowToken.cancel();
    _chapters.clear();
    _desiredKeys = const [];
    _failures.clear();
    _resetLoadStates();
    // Keep the notifier undisposed until the serial queue drains so an
    // in-flight load can finish against a closed queue without notifying.
    unawaited(() async {
      await _queue.close();
      super.dispose();
    }());
  }
}
