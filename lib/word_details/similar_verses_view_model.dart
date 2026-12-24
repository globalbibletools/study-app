import 'dart:collection';
import 'dart:math' as math;

import 'package:database_builder/database_builder.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/design/components/windowed_list.dart';
import 'package:gbt/services/bible/bible_database.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/common/resource_language_text_direction.dart';
import 'package:gbt/word_details/ui/components/verse_results_list.dart';

enum SearchType { root, exact }

class _TranslationState {
  const _TranslationState({
    required this.database,
    required this.direction,
    required this.badge,
  });

  final BibleDatabase? database;
  final TextDirection direction;
  final String badge;
}

class SimilarVersesViewModel extends ChangeNotifier {
  final _db = getIt<HebrewGreekDatabase>();
  final _settings = getIt<UserSettings>();
  final _resourceService = getIt<ResourceService>();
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

  final Map<String, _TranslationState> _translations = {};

  bool get isRtl => _strongsCode.startsWith('H');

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
    _selectedBibles = _settings.occurrenceParallelBibles.toSet();
    await _pageCommands.run(() => _syncTranslations(_selectedBibles));
    await _refreshAvailableBibles();

    await _totalCount(SearchType.root);
    _loader = _buildLoader(SearchType.root);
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
      final isInstalled =
          resource.installableDetails?.installState == InstallState.installed ||
          await _resourceService.resourceExists(
            ResourceType.bible,
            resource.id,
          );

      if (!isInstalled) {
        try {
          await _resourceService.acquireResource(
            ResourceType.bible,
            resource.id,
            respectDeclineCache: false,
          );
        } on ResourceAcquisitionException {
          return;
        }
      }

      final selected = {..._selectedBibles};
      if (selected.contains(resource.id)) {
        selected.remove(resource.id);
      } else {
        selected.add(resource.id);
      }

      await _settings.setOccurrenceParallelBibles(selected.toList());
      await _pageCommands.run(() => _syncTranslations(selected));
      await _refreshAvailableBibles();

      _setState(() {
        _selectedBibles = selected;
        _loader = _buildLoader(_searchType);
      });
    });
  }

  Future<void> _refreshAvailableBibles() async {
    try {
      final bibles = await _resourceService.getResourcesByType(
        ResourceType.bible,
      );
      _availableBibles = bibles;
    } catch (e, stackTrace) {
      log.error(
        'Error loading available bible translations',
        error: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _syncTranslations(Set<String> selectedBibles) async {
    final removedBibles = _translations.keys
        .where((id) => !selectedBibles.contains(id))
        .toList();
    for (final id in removedBibles) {
      final translation = _translations.remove(id);
      await translation?.database?.close();
    }
    for (final id in selectedBibles) {
      if (!_translations.containsKey(id)) {
        await _enableTranslation(id);
      }
    }
  }

  Future<void> _enableTranslation(String bibleId) async {
    BibleDatabase? database;
    try {
      if (await _resourceService.resourceExists(ResourceType.bible, bibleId)) {
        final path = await _resourceService.getResourceLocalPath(
          ResourceType.bible,
          bibleId,
        );
        database = await BibleDatabase.open(path);
      }
    } catch (e, stackTrace) {
      log.error(
        'Error opening parallel bible $bibleId',
        error: e,
        stackTrace: stackTrace,
      );
    }

    var direction = TextDirection.ltr;
    try {
      final language = await _resourceService.getLanguageForResource(
        ResourceType.bible,
        bibleId,
      );
      direction = language?.textDirection.toTextDirection ?? TextDirection.ltr;
    } catch (e, stackTrace) {
      log.error(
        'Error loading language for parallel bible $bibleId',
        error: e,
        stackTrace: stackTrace,
      );
    }

    _translations[bibleId] = _TranslationState(
      database: database,
      direction: direction,
      badge: _getBadge(bibleId),
    );
  }

  Future<Map<Reference, List<ParallelVerseData>>> _loadParallelVerses(
    List<Reference> references,
    Set<String> selectedBibles,
  ) async {
    final result = {
      for (final reference in references) reference: <ParallelVerseData>[],
    };
    if (references.isEmpty || selectedBibles.isEmpty) return result;

    for (final bibleId in selectedBibles) {
      final translation = _translations[bibleId];
      final db = translation?.database;
      if (db == null) continue;
      try {
        final verseTexts = await db.getVerses(references);
        for (final reference in references) {
          final text = verseTexts[reference];
          if (text != null && text.isNotEmpty) {
            result[reference]!.add(
              ParallelVerseData(
                bibleId: bibleId,
                badge: translation?.badge ?? _getBadge(bibleId),
                text: text,
                textDirection: translation?.direction ?? TextDirection.ltr,
              ),
            );
          }
        }
      } catch (e, stackTrace) {
        log.error(
          'Error loading parallel verses for $bibleId',
          error: e,
          stackTrace: stackTrace,
        );
      }
    }

    return result;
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
    _disposal ??= () async {
      await _commands.close();
      await _pageCommands.close();
      for (final translation in _translations.values) {
        await translation.database?.close();
      }
      _translations.clear();
      super.dispose();
    }();
  }
}
