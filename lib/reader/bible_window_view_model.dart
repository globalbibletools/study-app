import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/resources/resource_language.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:scripture/scripture.dart';

@immutable
class BibleChapterKey {
  const BibleChapterKey({
    required this.bibleId,
    required this.bookId,
    required this.chapter,
  });

  final String bibleId;
  final int bookId;
  final int chapter;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BibleChapterKey &&
          runtimeType == other.runtimeType &&
          bibleId == other.bibleId &&
          bookId == other.bookId &&
          chapter == other.chapter;

  @override
  int get hashCode => Object.hash(bibleId, bookId, chapter);

  @override
  String toString() => 'BibleChapterKey($bibleId, $bookId, $chapter)';
}

@immutable
class BibleChapterState {
  const BibleChapterState({
    required this.key,
    this.lines,
    this.loading = false,
    this.error,
    this.textDirection = ResourceLanguageTextDirection.ltr,
  });

  const BibleChapterState.loading(this.key)
    : lines = null,
      loading = true,
      error = null,
      textDirection = ResourceLanguageTextDirection.ltr;

  final BibleChapterKey key;
  final List<UsfmLine>? lines;
  final bool loading;
  final Object? error;
  final ResourceLanguageTextDirection textDirection;

  bool get hasError => error != null;
}

@immutable
class BibleScrollState {
  const BibleScrollState({required this.reference, this.fraction = 0});

  final Reference reference;
  final double fraction;

  ChapterIdentifier get chapter =>
      ChapterIdentifier(reference.bookId, reference.chapter);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BibleScrollState &&
          runtimeType == other.runtimeType &&
          reference == other.reference &&
          fraction == other.fraction;

  @override
  int get hashCode => Object.hash(reference, fraction);

  @override
  String toString() => 'BibleScrollState($reference @ $fraction)';
}

class BibleWindowViewModel extends ChangeNotifier {
  BibleWindowViewModel({
    required BibleService bibleService,
    required BibleNavigation bibleNavigation,
    required ValueListenable<String> currentBible,
    required Reference initialReference,
    double initialFraction = 0,
    this.windowRadius = 2,
  }) : _bibleService = bibleService,
       _bibleNavigation = bibleNavigation,
       _currentBible = currentBible,
       _bibleId = currentBible.value,
       _scrollState = BibleScrollState(
         reference: initialReference,
         fraction: initialFraction.clamp(0.0, 1.0),
       ),
       _centerChapter = ChapterIdentifier(
         initialReference.bookId,
         initialReference.chapter,
       ) {
    _currentBible.addListener(_onCurrentBibleChanged);
    _deriveWindow();
  }

  final BibleService _bibleService;
  final BibleNavigation _bibleNavigation;
  final ValueListenable<String> _currentBible;
  final int windowRadius;
  final _queue = SerialQueue();

  final Map<BibleChapterKey, BibleChapterState> _chapters = {};
  late final Map<BibleChapterKey, BibleChapterState> _chaptersView =
      UnmodifiableMapView(_chapters);
  List<BibleChapterKey> _windowChapters = const [];

  String _bibleId;
  BibleScrollState _scrollState;
  ChapterIdentifier _centerChapter;
  int? _previousChapterOrdinal;
  int _windowGeneration = 0;
  bool _disposed = false;

  String get bibleId => _bibleId;

  BibleScrollState get scrollState => _scrollState;

  List<BibleChapterKey> get windowChapters => _windowChapters;

  Map<BibleChapterKey, BibleChapterState> get chapters => _chaptersView;

  Future<void> get idle => _queue.idle;

  bool isLastChapter(int bookId, int chapter) {
    final next = _bibleNavigation.getNextChapter(
      ChapterIdentifier(bookId, chapter),
    );
    return next == null;
  }

  void updateScrollState(Reference reference, {double fraction = 0}) {
    if (_disposed) return;
    final next = BibleScrollState(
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

  void _onCurrentBibleChanged() {
    if (_disposed) return;
    final next = _currentBible.value;
    if (next == _bibleId) return;
    _bibleId = next;
    _deriveWindow(force: true);
  }

  void _deriveWindow({bool force = false}) {
    if (_disposed) return;

    final ids = _chaptersAround(_centerChapter, windowRadius);
    final nextKeys = [
      for (final id in ids)
        BibleChapterKey(
          bibleId: _bibleId,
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

    final toLoad = <BibleChapterKey>[];
    for (final key in nextKeys) {
      final existing = _chapters[key];
      if (existing != null && !existing.loading) continue;
      _chapters.putIfAbsent(key, () => BibleChapterState.loading(key));
      toLoad.add(key);
    }

    final centerKey = BibleChapterKey(
      bibleId: _bibleId,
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
    BibleChapterKey a,
    BibleChapterKey b, {
    required List<BibleChapterKey> nextKeys,
    required BibleChapterKey centerKey,
    required bool forward,
  }) {
    int priority(BibleChapterKey key) {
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

  void _scheduleLoad(BibleChapterKey key, int generation) {
    final future = _queue.run<void>(() async {
      if (_disposed || generation != _windowGeneration) return;
      if (!_chapters.containsKey(key)) return;

      BibleChapterState next;
      try {
        final lines = await _bibleService.getChapter(
          key.bookId,
          key.chapter,
          bibleId: key.bibleId,
        );
        if (_disposed || generation != _windowGeneration) return;
        if (!_chapters.containsKey(key)) return;
        next = BibleChapterState(
          key: key,
          lines: List.unmodifiable(lines),
          textDirection: _bibleService.currentTextDirection,
        );
      } catch (error) {
        if (_disposed || generation != _windowGeneration) return;
        if (!_chapters.containsKey(key)) return;
        next = BibleChapterState(key: key, error: error);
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
    _currentBible.removeListener(_onCurrentBibleChanged);
    _chapters.clear();
    unawaited(() async {
      await _queue.close();
      super.dispose();
    }());
  }
}
