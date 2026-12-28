import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/cancellation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/services/service_locator.dart';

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

enum _Edge { seed, leading, trailing }

abstract class ChapterWindowViewModel<C> extends ChangeNotifier {
  final _bibleNavigation = getIt<BibleNavigation>();

  ChapterWindowViewModel({
    required this.sourceId,
    required Reference initialReference,
    this.evictionRadius = 3,
  }) : _currentChapter = ChapterIdentifier(
         initialReference.bookId,
         initialReference.chapter,
       ) {
    ensure(initialReference);
  }

  Future<C> loadChapter(ChapterWindowKey key);

  final _queue = SerialQueue();
  Future<void> get idle => _queue.idle;

  final String sourceId;
  final int evictionRadius;

  ChapterIdentifier _currentChapter;

  /// The chapter the reader is positioned in, at verse granularity of 1.
  Reference get currentChapter => Reference(
    bookId: _currentChapter.bookId,
    chapter: _currentChapter.chapter,
    verse: 1,
  );

  final _chapters = <LoadedChapter<C>>[];
  late final _chaptersView = UnmodifiableListView(_chapters);
  List<LoadedChapter<C>> get chapters => _chaptersView;

  final _edgeStates = <_Edge, WindowEdgeState>{
    for (final edge in _Edge.values) edge: const WindowEdgeState.idle(),
  };
  WindowEdgeState get seedState => _edgeStates[_Edge.seed]!;
  WindowEdgeState get leadingState => _edgeStates[_Edge.leading]!;
  WindowEdgeState get trailingState => _edgeStates[_Edge.trailing]!;

  final _failures = <ChapterWindowKey, Object>{};
  CancellationToken _windowToken = CancellationToken();

  bool isLastChapter(int bookId, int chapter) =>
      _bibleNavigation.getNextChapter(ChapterIdentifier(bookId, chapter)) ==
      null;

  void ensure(Reference reference) {
    if (_disposed || !_isValidChapter(reference.bookId, reference.chapter)) {
      return;
    }
    final target = ChapterIdentifier(reference.bookId, reference.chapter);
    final key = _keyFor(target);
    if (_chapters.isNotEmpty && _isWithinLoadedRange(key)) {
      _currentChapter = target;
      if (_evict()) notifyListeners();
      return;
    }
    if (_seedTargets(key)) return;
    _resetTo(key, target);
    notifyListeners();
  }

  /// Whether a seed load for [key] is already in flight or has failed, so a
  /// repeat [ensure] must leave it alone instead of cancelling and
  /// restarting it; [retry] is the way out of a failed seed.
  bool _seedTargets(ChapterWindowKey key) {
    final seed = _edgeStates[_Edge.seed]!;
    return _chapters.isEmpty && !seed.isIdle && seed.targetKey == key;
  }

  void extendLeading() => _extend(_Edge.leading);

  void extendTrailing() => _extend(_Edge.trailing);

  void _extend(_Edge edge) {
    if (_disposed || _chapters.isEmpty || !_edgeStates[edge]!.isIdle) return;
    final edgeKey = edge == _Edge.leading
        ? _chapters.first.key
        : _chapters.last.key;
    final identifier = ChapterIdentifier(edgeKey.bookId, edgeKey.chapter);
    final next = edge == _Edge.leading
        ? _bibleNavigation.getPreviousChapter(identifier)
        : _bibleNavigation.getNextChapter(identifier);
    if (next == null || !_isValidChapter(next.bookId, next.chapter)) return;
    _startEdgeLoad(edge, _keyFor(next));
  }

  void retry() {
    if (_disposed) return;
    final failed = {
      for (final entry in _edgeStates.entries)
        if (entry.value.hasError) entry.key: entry.value.targetKey!,
    };
    if (failed.isEmpty) return;
    _failures.clear();
    for (final entry in failed.entries) {
      _edgeStates[entry.key] = WindowEdgeState.loading(entry.value);
      _load(entry.value, edge: entry.key);
    }
    notifyListeners();
  }

  void _resetTo(ChapterWindowKey key, ChapterIdentifier target) {
    _windowToken.cancel();
    _windowToken = CancellationToken();
    _failures.clear();
    _edgeStates.updateAll((_, _) => const WindowEdgeState.idle());
    _chapters.clear();
    _currentChapter = target;
    _edgeStates[_Edge.seed] = WindowEdgeState.loading(key);
    _load(key, edge: _Edge.seed);
  }

  void _startEdgeLoad(_Edge edge, ChapterWindowKey key) {
    final failure = _failures[key];
    _edgeStates[edge] = failure == null
        ? WindowEdgeState.loading(key)
        : WindowEdgeState.error(key, failure);
    if (failure == null) _load(key, edge: edge);
    notifyListeners();
  }

  void _load(ChapterWindowKey key, {required _Edge edge}) {
    final token = _windowToken;
    _enqueue(() async {
      final C content;
      try {
        content = await token.guard(loadChapter(key));
      } on CancelledError {
        return;
      } catch (error) {
        if (_disposed) return;
        _failures[key] = error;
        _edgeStates[edge] = WindowEdgeState.error(key, error);
        notifyListeners();
        return;
      }

      if (_disposed || token.isCancelled) return;
      _failures.remove(key);
      _edgeStates[edge] = const WindowEdgeState.idle();
      final loaded = LoadedChapter(key: key, content: content);
      if (edge == _Edge.leading) {
        _chapters.insert(0, loaded);
      } else {
        _chapters.add(loaded);
      }
      notifyListeners();
    });
  }

  void _enqueue(Future<void> Function() action) {
    unawaited(_queue.run<void>(action).catchError((_) {}));
  }

  bool _evict() {
    final index = _chapters.indexWhere(
      (chapter) =>
          chapter.key.bookId == _currentChapter.bookId &&
          chapter.key.chapter == _currentChapter.chapter,
    );
    if (index < 0) return false;
    final low = index > evictionRadius ? index - evictionRadius : 0;
    final high = index + evictionRadius + 1;
    final end = high < _chapters.length ? high : _chapters.length;
    if (low == 0 && end == _chapters.length) return false;
    _chapters.removeRange(end, _chapters.length);
    _chapters.removeRange(0, low);
    return true;
  }

  bool _isWithinLoadedRange(ChapterWindowKey target) =>
      _compareKeys(_chapters.first.key, target) <= 0 &&
      _compareKeys(_chapters.last.key, target) >= 0;

  int _compareKeys(ChapterWindowKey a, ChapterWindowKey b) =>
      a.bookId == b.bookId
      ? a.chapter.compareTo(b.chapter)
      : a.bookId.compareTo(b.bookId);

  ChapterWindowKey _keyFor(ChapterIdentifier id) => ChapterWindowKey(
    sourceId: sourceId,
    bookId: id.bookId,
    chapter: id.chapter,
  );

  bool _isValidChapter(int bookId, int chapter) {
    if (bookId < 1 || chapter < 1) return false;
    final count = _bibleNavigation.getChapterCount(bookId);
    return count > 0 && chapter <= count;
  }

  bool _disposed = false;

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _windowToken.cancel();
    unawaited(_queue.close());
    super.dispose();
  }
}
