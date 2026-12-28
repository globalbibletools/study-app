import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:database_builder/database_builder.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/data/bible_repository.dart';
import 'package:gbt/design/components/windowed_list.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/rxutils/subscription_mixin.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/common/resource_language_text_direction.dart';
import 'package:gbt/word_study/ui/verse_results_list.dart';

enum SearchType { root, exact }

class SimilarVersesViewModel extends ChangeNotifier with SubscriptionMixin {
  final _db = getIt<HebrewGreekDatabase>();
  final _glossRepository = getIt<GlossRepository>();
  final _bibleRepository = getIt<BibleRepository>();
  final _settings = getIt<SettingsRepository>();
  final _resourceService = getIt<ResourceService>();
  final _resourceRepository = getIt<ResourceRepository>();
  final _commands = SerialQueue();
  final _pageCommands = SerialQueue();
  final Map<SearchType, Future<int>> _countFutures = {};

  SimilarVersesViewModel._(this._word, this._strongsCode);

  final String _word;
  final String _strongsCode;

  static Future<SimilarVersesViewModel> create(
    String word,
    String strongsCode,
  ) async {
    final viewModel = SimilarVersesViewModel._(word, strongsCode);

    try {
      await viewModel._load();
    } catch (_) {
      viewModel.dispose();
      await viewModel._disposal!;
      rethrow;
    }

    return viewModel;
  }

  String? _root;
  String? get root => _root;

  WindowedListLoader<VerseResult>? _loader;
  WindowedListLoader<VerseResult> get loader => _loader!;

  SearchType _searchType = SearchType.root;
  SearchType get searchType => _searchType;

  List<Resource> _availableBibles = const [];
  List<Resource> get availableBibles => UnmodifiableListView(_availableBibles);

  Set<String> _selectedBibles = {};
  bool isBibleSelected(String bibleId) => _selectedBibles.contains(bibleId);
  List<String> get selectedParallelBibles =>
      UnmodifiableListView(_selectedBibles.toList());

  bool get isRtl => _strongsCode.startsWith('H');

  String get glossLangCode => _settings.glossLang.value;

  TextDirection _glossTextDirection = TextDirection.ltr;
  TextDirection get glossTextDirection => _glossTextDirection;

  Future<int> _countReferences(SearchType searchType) {
    return searchType == SearchType.root
        ? _db.countVersesForStrongsCode(_strongsCode)
        : _db.countSearchExactMatchNoPunctuation(_word);
  }

  Future<int> _totalCount(SearchType searchType) async {
    final existing = _countFutures[searchType];
    if (existing != null) {
      try {
        return await existing;
      } catch (_) {
        if (identical(_countFutures[searchType], existing)) {
          _countFutures.remove(searchType);
        }
        rethrow;
      }
    }

    final future = _countReferences(searchType);
    _countFutures[searchType] = future;
    try {
      return await future;
    } catch (_) {
      if (identical(_countFutures[searchType], future)) {
        _countFutures.remove(searchType);
      }
      rethrow;
    }
  }

  Future<List<Reference>> _fetchReferencePage(
    SearchType searchType, {
    required int offset,
    required int limit,
  }) {
    return searchType == SearchType.root
        ? _db.versesForStrongsCodePage(
            _strongsCode,
            offset: offset,
            limit: limit,
          )
        : _db.searchExactMatchNoPunctuationPage(
            _word,
            offset: offset,
            limit: limit,
          );
  }

  WindowedListLoader<VerseResult> _buildLoader(SearchType searchType) {
    final selectedBibles = Set<String>.of(_selectedBibles);
    return ({
      required int? cursor,
      required int limit,
      required WindowedListDirection direction,
    }) {
      return _pageCommands.run(
        () => _loadPage(
          searchType: searchType,
          selectedBibles: selectedBibles,
          cursor: cursor,
          limit: limit,
          direction: direction,
        ),
      );
    };
  }

  int _clampOffset(int value, int total) {
    if (value < 0) return 0;
    if (value > total) return total;
    return value;
  }

  Future<WindowedListPage<VerseResult>> _loadPage({
    required SearchType searchType,
    required Set<String> selectedBibles,
    required int? cursor,
    required int limit,
    required WindowedListDirection direction,
  }) async {
    final total = await _totalCount(searchType);
    final int start;
    final int end;
    if (direction == WindowedListDirection.backward) {
      end = _clampOffset(cursor ?? total, total);
      start = math.max(0, end - limit);
    } else {
      start = _clampOffset(cursor ?? 0, total);
      end = math.min(start + limit, total);
    }

    if (start >= end) {
      return WindowedListPage<VerseResult>(
        items: const [],
        previousCursor: start > 0 ? start : null,
        nextCursor: end < total ? end : null,
        totalCount: total,
      );
    }

    final references = await _fetchReferencePage(
      searchType,
      offset: start,
      limit: end - start,
    );
    final wordsFuture = Future.wait(
      references.map((reference) => getVerseWords(reference)),
    );
    final parallelFuture = _loadParallelVerses(references, selectedBibles);
    final words = await wordsFuture;
    final parallel = await parallelFuture;

    final results = <VerseResult>[];
    for (var i = 0; i < references.length; i++) {
      final reference = references[i];
      final wordList = words[i];
      final highlightedWordIds = {
        for (final word in wordList)
          if (isWordHighlighted(word, searchType)) word.id,
      };
      results.add(
        VerseResult(
          reference: reference,
          words: wordList,
          highlightedWordIds: highlightedWordIds,
          parallelVerses: parallel[reference] ?? const [],
        ),
      );
    }

    final pageEnd = start + references.length;
    return WindowedListPage<VerseResult>(
      items: List.unmodifiable(results),
      previousCursor: start > 0 ? start : null,
      nextCursor: pageEnd < total ? pageEnd : null,
      totalCount: total,
    );
  }

  Future<void> _load() async {
    _root = await _db.strongsCodeRoot(_strongsCode);
    _selectedBibles = _settings.occurrenceParallelBibles.value.toSet();
    _settings.glossLang.addListener(_onGlossLangChanged);
    await _refreshGlossTextDirection();
    await _subscribeAvailableBibles();

    await _totalCount(SearchType.root);
    _loader = _buildLoader(SearchType.root);
  }

  Future<void> _refreshGlossTextDirection() async {
    final direction = await _glossRepository.getTextDirection(glossLangCode);
    if (_disposed) return;
    final next = direction.toTextDirection;
    if (_glossTextDirection == next) return;
    _setState(() {
      _glossTextDirection = next;
    });
  }

  void _onGlossLangChanged() {
    unawaited(_refreshGlossTextDirection());
  }

  Future<void> _subscribeAvailableBibles() {
    return deriveStream(
      _resourceRepository.watchResourcesByType(ResourceType.bible),
      (resources) {
        if (listEquals(_availableBibles, resources)) return;
        _setState(() {
          _availableBibles = resources;
        });
      },
      onError: (error, stackTrace) {
        log.error(
          'Error loading available bible translations',
          error: error,
          stackTrace: stackTrace,
        );
        if (_availableBibles.isEmpty) return;
        _setState(() {
          _availableBibles = const [];
        });
      },
    );
  }

  Future<void> search(SearchType searchType) {
    return _commands.run(() async {
      if (_searchType == searchType) return;

      _searchType = searchType;
      _setState(() {
        _loader = _buildLoader(searchType);
      });
    });
  }

  Future<void> reloadParallelVerses() {
    return _commands.runCoalesced('refresh', () async {
      _setState(() {
        _loader = _buildLoader(_searchType);
      });
    });
  }

  Future<void> toggleBible(Resource resource) {
    return _commands.run(() async {
      final selected = {..._selectedBibles};
      if (selected.contains(resource.id)) {
        selected.remove(resource.id);
      } else {
        try {
          await _resourceService.acquireResource(
            ResourceType.bible,
            resource.id,
            respectDeclineCache: false,
          );
        } on ResourceAcquisitionException {
          return;
        }
        selected.add(resource.id);
      }

      await _settings.occurrenceParallelBibles.set(selected.toList());

      _setState(() {
        _selectedBibles = selected;
        _loader = _buildLoader(_searchType);
      });
    });
  }

  Future<Map<Reference, List<ParallelVerseData>>> _loadParallelVerses(
    List<Reference> references,
    Set<String> selectedBibles,
  ) async {
    final result = {
      for (final reference in references) reference: <ParallelVerseData>[],
    };
    if (references.isEmpty || selectedBibles.isEmpty) return result;

    final versesByBible = await _fetchVerses(
      references,
      Set<String>.of(selectedBibles),
    );

    for (final entry in versesByBible.entries) {
      final bibleId = entry.key;
      final verseTexts = entry.value;
      final direction = await _loadTextDirection(bibleId);
      final badge = _getBadge(bibleId);
      for (final reference in references) {
        final text = verseTexts[reference];
        if (text != null && text.isNotEmpty) {
          result[reference]!.add(
            ParallelVerseData(
              bibleId: bibleId,
              badge: badge,
              text: text,
              textDirection: direction,
            ),
          );
        }
      }
    }

    return result;
  }

  Future<Map<String, Map<Reference, String>>> _fetchVerses(
    List<Reference> references,
    Set<String> selectedBibles,
  ) async {
    final remaining = Set<String>.of(selectedBibles);
    final results = <String, Map<Reference, String>>{};
    while (remaining.isNotEmpty) {
      try {
        results.addAll(await _bibleRepository.getVerses(remaining, references));
        return results;
      } on ResourceMissingException catch (e) {
        if (!remaining.remove(e.id)) {
          log.error(
            'Error loading parallel verses',
            error: e,
            stackTrace: StackTrace.current,
          );
          return results;
        }
        await _removeUnavailableBible(e.id);
      } catch (e, stackTrace) {
        log.error(
          'Error loading parallel verses',
          error: e,
          stackTrace: stackTrace,
        );
        return results;
      }
    }
    return results;
  }

  Future<TextDirection> _loadTextDirection(String bibleId) async {
    try {
      final language = await _resourceRepository.getLanguageForResource(
        ResourceType.bible,
        bibleId,
      );
      return language?.textDirection.toTextDirection ?? TextDirection.ltr;
    } catch (e, stackTrace) {
      log.error(
        'Error loading language for parallel bible $bibleId',
        error: e,
        stackTrace: stackTrace,
      );
      return TextDirection.ltr;
    }
  }

  Future<void> _removeUnavailableBible(String bibleId) async {
    if (!_selectedBibles.remove(bibleId)) return;
    await _settings.occurrenceParallelBibles.set(_selectedBibles.toList());
    _setState(() {
      _loader = _buildLoader(_searchType);
    });
  }

  String _getBadge(String bibleId) {
    final parts = bibleId.split('_');
    if (parts.length > 1) {
      return parts.last.toUpperCase();
    }
    return bibleId.toUpperCase();
  }

  Future<List<HebrewGreekWord>> getVerseWords(Reference reference) {
    return _db.wordsForVerse(reference, includeStrongs: true);
  }

  bool isWordHighlighted(HebrewGreekWord word, [SearchType? searchType]) {
    final type = searchType ?? _searchType;
    if (type == SearchType.exact) {
      return removePunctuation(word.text) == removePunctuation(_word);
    }
    return word.strongsCode == _strongsCode;
  }

  bool _disposed = false;
  Future<void>? _disposal;

  void _setState(VoidCallback fn) {
    if (_disposed) return;
    fn();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _settings.glossLang.removeListener(_onGlossLangChanged);
    disposeSubscriptions();
    _disposal ??= () async {
      await _commands.close();
      await _pageCommands.close();
      super.dispose();
    }();
  }
}
