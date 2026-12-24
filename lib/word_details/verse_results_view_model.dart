import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' show TextDirection;

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/services/logging/log.dart' as log;

class VerseResultsPage {
  const VerseResultsPage({required this.references, this.nextCursor});

  final List<Reference> references;
  final int? nextCursor;
}

typedef VerseResultsLoader = Future<VerseResultsPage> Function(int? cursor);

VerseResultsLoader fullListVerseResultsLoader(
  Future<List<Reference>> Function() query, {
  int pageSize = 50,
}) {
  assert(pageSize > 0);
  Future<List<Reference>>? allFuture;
  return (cursor) async {
    final future = allFuture ??= query();
    final List<Reference> all;
    try {
      all = await future;
    } catch (_) {
      if (allFuture == future) allFuture = null;
      rethrow;
    }

    final start = cursor ?? 0;
    if (start >= all.length) {
      return const VerseResultsPage(references: [], nextCursor: null);
    }

    final end = math.min(start + pageSize, all.length);
    return VerseResultsPage(
      references: List.unmodifiable(all.sublist(start, end)),
      nextCursor: end < all.length ? end : null,
    );
  };
}

class VerseResultsViewModel extends ChangeNotifier {
  VerseResultsViewModel({
    required VerseResultsLoader loader,
    required this.wordsForReference,
    required this.highlightPredicate,
    required TextDirection textDirection,
  }) : _loader = loader,
       _textDirection = textDirection;

  VerseResultsLoader _loader;
  final Future<List<HebrewGreekWord>> Function(Reference reference)
  wordsForReference;
  final bool Function(HebrewGreekWord word) highlightPredicate;
  final _commands = SerialQueue();

  TextDirection _textDirection;
  TextDirection get textDirection => _textDirection;

  List<Reference> _references = const [];
  List<Reference> get references => UnmodifiableListView(_references);

  int? _nextCursor;
  bool _hasMore = false;
  bool get hasMore => _hasMore;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  Future<void> loadFirstPage() {
    return _commands.run(() async {
      if (_disposed) return;
      final page = await _loader(null);
      if (_disposed) return;
      _setState(() {
        _applyFirstPage(page);
      });
    });
  }

  Future<void> reloadWith(VerseResultsLoader loader) {
    return _commands.run(() async {
      if (_disposed) return;
      final page = await loader(null);
      if (_disposed) return;
      _loader = loader;
      _setState(() {
        _applyFirstPage(page);
      });
    });
  }

  void _applyFirstPage(VerseResultsPage page) {
    _references = List.of(page.references);
    _nextCursor = page.nextCursor;
    _hasMore = page.nextCursor != null;
    _isLoading = false;
  }

  Future<void> loadNextPage() {
    if (_disposed || !_hasMore) return Future.value();
    return _commands.runCoalesced('loadNextPage', () async {
      if (_disposed || !_hasMore) return;
      _setState(() {
        _isLoading = true;
      });

      try {
        final page = await _loader(_nextCursor);
        if (_disposed) return;
        _setState(() {
          _references = [..._references, ...page.references];
          _nextCursor = page.nextCursor;
          _hasMore = page.nextCursor != null;
          _isLoading = false;
        });
      } catch (error, stackTrace) {
        log.error(
          'Error loading next verse results page',
          error: error,
          stackTrace: stackTrace,
        );
        if (!_disposed) {
          _setState(() {
            _isLoading = false;
          });
        }
      }
    });
  }

  void setTextDirection(TextDirection textDirection) {
    if (_disposed || _textDirection == textDirection) return;
    _setState(() {
      _textDirection = textDirection;
    });
  }

  bool _disposed = false;

  void _setState(VoidCallback fn) {
    if (_disposed) return;
    fn();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(() async {
      await _commands.close();
      super.dispose();
    }());
  }
}
