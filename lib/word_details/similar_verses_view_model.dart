import 'dart:collection';

import 'package:database_builder/database_builder.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/services/bible/bible_database.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/common/resource_language_text_direction.dart';
import 'package:gbt/ui/common/verse_list_item.dart';
import 'package:gbt/word_details/verse_results_loader.dart';

enum SearchType { root, exact }

typedef _ParallelCaches = ({
  Map<String, BibleDatabase> databases,
  Map<String, Map<Reference, String>> verseTexts,
  Map<String, TextDirection> textDirections,
});

class SimilarVersesViewModel extends ChangeNotifier {
  final _db = getIt<HebrewGreekDatabase>();
  final _settings = getIt<UserSettings>();
  final _resourceService = getIt<ResourceService>();
  final _commands = SerialQueue();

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

  VerseResultsLoader? _loader;
  VerseResultsLoader get loader => _loader!;

  Future<List<Reference>> _referencesFuture = Future.value(const []);

  SearchType _searchType = SearchType.root;
  SearchType get searchType => _searchType;

  List<Resource> _availableBibles = const [];
  List<Resource> get availableBibles => UnmodifiableListView(_availableBibles);

  Set<String> _selectedBibles = {};
  bool isBibleSelected(String bibleId) => _selectedBibles.contains(bibleId);
  List<String> get selectedParallelBibles =>
      UnmodifiableListView(_selectedBibles.toList());

  final Map<String, BibleDatabase> _translationDbs = {};
  final Map<String, Map<Reference, String>> _parallelVerseCache = {};
  final Map<String, TextDirection> _translationDirections = {};

  bool get isRtl => _strongsCode.startsWith('H');

  Future<List<Reference>> _fetchReferences(SearchType searchType) {
    return searchType == SearchType.root
        ? _db.allVersesForStrongsCode(_strongsCode)
        : _db.searchExactMatchNoPunctuation(_word);
  }

  VerseResultsLoader _buildLoader(
    SearchType searchType,
    Future<List<Reference>> referencesFuture,
  ) {
    return fullListVerseResultsLoader(
      query: () => referencesFuture,
      loadResult: (reference) => _loadResult(reference, searchType),
    );
  }

  Future<void> _load() async {
    _root = await _db.strongsCodeRoot(_strongsCode);
    _selectedBibles = _settings.occurrenceParallelBibles.toSet();
    await _refreshAvailableBibles();

    final referencesFuture = _fetchReferences(SearchType.root);
    final references = await referencesFuture;
    _referencesFuture = referencesFuture;
    final caches = await _computeParallelCaches(references, _selectedBibles);
    _applyParallelCaches(caches);
    _loader = _buildLoader(SearchType.root, referencesFuture);
  }

  Future<void> search(SearchType searchType) {
    return _commands.run(() async {
      if (_searchType == searchType) return;

      final referencesFuture = _fetchReferences(searchType);
      final references = await referencesFuture;
      final caches = await _computeParallelCaches(references, _selectedBibles);

      _searchType = searchType;
      _referencesFuture = referencesFuture;
      _applyParallelCaches(caches);
      _setState(() {
        _loader = _buildLoader(searchType, referencesFuture);
      });
    });
  }

  Future<void> reloadParallelVerses() {
    return _commands.runCoalesced('refresh', () async {
      final references = await _referencesFuture;
      final caches = await _computeParallelCaches(references, _selectedBibles);
      _setState(() {
        _applyParallelCaches(caches);
        _loader = _buildLoader(_searchType, _referencesFuture);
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
      final references = await _referencesFuture;
      final caches = await _computeParallelCaches(references, selected);
      await _refreshAvailableBibles();

      _setState(() {
        _selectedBibles = selected;
        _applyParallelCaches(caches);
        _loader = _buildLoader(_searchType, _referencesFuture);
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

  Future<_ParallelCaches> _computeParallelCaches(
    List<Reference> references,
    Set<String> selectedBibles,
  ) async {
    final databases = Map.of(_translationDbs);
    final textDirections = Map.of(_translationDirections);

    final removedBibles = databases.keys
        .where((id) => !selectedBibles.contains(id))
        .toList();
    for (final id in removedBibles) {
      await databases[id]?.close();
      databases.remove(id);
      textDirections.remove(id);
    }

    final verseTexts = <String, Map<Reference, String>>{};
    if (references.isNotEmpty) {
      for (final bibleId in selectedBibles) {
        try {
          if (!databases.containsKey(bibleId)) {
            if (await _resourceService.resourceExists(
              ResourceType.bible,
              bibleId,
            )) {
              final path = await _resourceService.getResourceLocalPath(
                ResourceType.bible,
                bibleId,
              );
              databases[bibleId] = await BibleDatabase.open(path);
            }
          }

          if (!textDirections.containsKey(bibleId)) {
            final language = await _resourceService.getLanguageForResource(
              ResourceType.bible,
              bibleId,
            );
            textDirections[bibleId] =
                language?.textDirection.toTextDirection ?? TextDirection.ltr;
          }

          final db = databases[bibleId];
          if (db != null) {
            verseTexts[bibleId] = await db.getVerses(references);
          }
        } catch (e, stackTrace) {
          log.error(
            'Error loading parallel verses for $bibleId',
            error: e,
            stackTrace: stackTrace,
          );
        }
      }
    }

    return (
      databases: databases,
      verseTexts: verseTexts,
      textDirections: textDirections,
    );
  }

  void _applyParallelCaches(_ParallelCaches caches) {
    _translationDbs
      ..clear()
      ..addAll(caches.databases);
    _parallelVerseCache
      ..clear()
      ..addAll(caches.verseTexts);
    _translationDirections
      ..clear()
      ..addAll(caches.textDirections);
  }

  String _getBadge(String bibleId) {
    final parts = bibleId.split('_');
    if (parts.length > 1) {
      return parts.last.toUpperCase();
    }
    return bibleId.toUpperCase();
  }

  List<ParallelVerseData> getParallelVersesFor(Reference reference) {
    final result = <ParallelVerseData>[];

    for (final bibleId in _selectedBibles) {
      final text = _parallelVerseCache[bibleId]?[reference];
      if (text != null && text.isNotEmpty) {
        result.add(
          ParallelVerseData(
            bibleId: bibleId,
            badge: _getBadge(bibleId),
            text: text,
            textDirection: _translationDirections[bibleId] ?? TextDirection.ltr,
          ),
        );
      }
    }

    return result;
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

  Future<VerseResult> _loadResult(
    Reference reference,
    SearchType searchType,
  ) async {
    final words = await getVerseWords(reference);
    final highlightedWordIds = {
      for (final word in words)
        if (isWordHighlighted(word, searchType)) word.id,
    };
    return VerseResult(
      reference: reference,
      words: words,
      highlightedWordIds: highlightedWordIds,
      parallelVerses: getParallelVersesFor(reference),
    );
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
      for (final db in _translationDbs.values) {
        await db.close();
      }
      _translationDbs.clear();
      _parallelVerseCache.clear();
      _translationDirections.clear();
      super.dispose();
    }();
  }
}
