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
class ChapterWindowEntry<C> {
  const ChapterWindowEntry({
    required this.key,
    this.content,
    this.loading = false,
    this.error,
  });

  const ChapterWindowEntry.loading(this.key)
    : content = null,
      loading = true,
      error = null;

  final ChapterWindowKey key;
  final C? content;
  final bool loading;
  final Object? error;

  bool get hasError => error != null;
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
    _deriveWindow();
  }

  final BibleNavigation _bibleNavigation;
  final Future<C> Function(ChapterWindowKey key) _load;
  final ValueListenable<String>? _sourceIdListenable;
  final int windowRadius;
  final _queue = SerialQueue();

  final Map<ChapterWindowKey, ChapterWindowEntry<C>> _chapters = {};
  late final Map<ChapterWindowKey, ChapterWindowEntry<C>> _chaptersView =
      UnmodifiableMapView(_chapters);
  List<ChapterWindowKey> _windowChapters = const [];

  String _sourceId;
  ChapterWindowScrollState _scrollState;
  ChapterIdentifier _centerChapter;
  int? _previousChapterOrdinal;
  int _windowGeneration = 0;
  bool _disposed = false;

  String get sourceId => _sourceId;

  ChapterWindowScrollState get scrollState => _scrollState;

  List<ChapterWindowKey> get windowChapters => _windowChapters;

  Map<ChapterWindowKey, ChapterWindowEntry<C>> get chapters => _chaptersView;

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
    _deriveWindow();
  }

  void reload() {
    if (_disposed) return;
    _deriveWindow(force: true);
  }

  void _onSourceChanged() {
    if (_disposed) return;
    final next = _sourceIdListenable!.value;
    if (next == _sourceId) return;
    _sourceId = next;
    _deriveWindow(force: true);
  }

  void _deriveWindow({bool force = false}) {
    if (_disposed) return;

    final ids = _chaptersAround(_centerChapter, windowRadius);
    final nextKeys = [
      for (final id in ids)
        ChapterWindowKey(
          sourceId: _sourceId,
          bookId: id.bookId,
          chapter: id.chapter,
        ),
    ];

    if (!force && listEquals(nextKeys, _windowChapters)) return;

    final previousOrdinal = _previousChapterOrdinal;
    final currentOrdinal = _chapterOrdinal(
      _centerChapter.bookId,
      _centerChapter.chapter,
    );
    final direction = previousOrdinal == null
        ? 0
        : currentOrdinal.compareTo(previousOrdinal);
    _previousChapterOrdinal = currentOrdinal;

    _windowGeneration++;
    _windowChapters = List.unmodifiable(nextKeys);

    final active = nextKeys.toSet();
    if (force) {
      _chapters.clear();
    } else {
      _chapters.removeWhere((key, _) => !active.contains(key));
    }

    final toLoad = <ChapterWindowKey>[];
    for (final key in nextKeys) {
      final existing = _chapters[key];
      if (existing != null && !existing.loading) continue;
      _chapters.putIfAbsent(key, () => ChapterWindowEntry.loading(key));
      toLoad.add(key);
    }

    final centerKey = ChapterWindowKey(
      sourceId: _sourceId,
      bookId: _centerChapter.bookId,
      chapter: _centerChapter.chapter,
    );
    final orderedToLoad = [...toLoad]
      ..sort(
        (a, b) => _loadPriority(
          a,
          b,
          nextKeys: nextKeys,
          centerKey: centerKey,
          forward: direction >= 0,
        ),
      );

    for (final key in orderedToLoad) {
      _scheduleLoad(key, _windowGeneration);
    }

    notifyListeners();
  }

  int _loadPriority(
    ChapterWindowKey a,
    ChapterWindowKey b, {
    required List<ChapterWindowKey> nextKeys,
    required ChapterWindowKey centerKey,
    required bool forward,
  }) {
    int priority(ChapterWindowKey key) {
      final index = nextKeys.indexOf(key);
      final centerIndex = nextKeys.indexOf(centerKey);
      final delta = index - centerIndex;
      if (delta == 0) return 0;
      if (forward) {
        return delta > 0 ? delta : 1000 - delta;
      }
      return delta < 0 ? -delta : 1000 + delta;
    }

    return priority(a).compareTo(priority(b));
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

  void _scheduleLoad(ChapterWindowKey key, int generation) {
    final future = _queue.run<void>(() async {
      if (_disposed || generation != _windowGeneration) return;
      if (!_chapters.containsKey(key)) return;

      ChapterWindowEntry<C> next;
      try {
        final content = await _load(key);
        if (_disposed || generation != _windowGeneration) return;
        if (!_chapters.containsKey(key)) return;
        next = ChapterWindowEntry(key: key, content: content);
      } catch (error) {
        if (_disposed || generation != _windowGeneration) return;
        if (!_chapters.containsKey(key)) return;
        next = ChapterWindowEntry(key: key, error: error);
      }

      _chapters[key] = next;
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
    unawaited(() async {
      await _queue.close();
      super.dispose();
    }());
  }
}
