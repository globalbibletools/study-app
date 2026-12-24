import 'package:database_builder/database_builder.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/services/bible/bible_database.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/common/resource_language_text_direction.dart';
import 'package:gbt/ui/common/verse_list_item.dart';

enum SearchType { root, exact }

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

  List<Reference> _similarVerses = const [];
  List<Reference> get similarVerses => _similarVerses;

  SearchType _searchType = SearchType.root;
  SearchType get searchType => _searchType;

  List<Resource> _availableBibles = const [];
  List<Resource> get availableBibles => _availableBibles;

  Set<String> _selectedBibles = {};
  bool isBibleSelected(String bibleId) => _selectedBibles.contains(bibleId);
  List<String> get selectedParallelBibles => List.unmodifiable(_selectedBibles);

  final Map<String, BibleDatabase> _translationDbs = {};
  final Map<String, Map<Reference, String>> _parallelVerseCache = {};
  final Map<String, TextDirection> _translationDirections = {};

  bool get isRtl => _strongsCode.startsWith('H');

  Future<void> _load() async {
    _root = await _db.strongsCodeRoot(_strongsCode);
    _similarVerses = await _db.allVersesForStrongsCode(_strongsCode);
    _selectedBibles = _settings.occurrenceParallelBibles.toSet();
    await _refreshAvailableBibles();
    await _reloadParallelVerses();
  }

  Future<void> search(SearchType searchType) {
    return _commands.run(() async {
      final references = searchType == SearchType.root
          ? await _db.allVersesForStrongsCode(_strongsCode)
          : await _db.searchExactMatchNoPunctuation(_word);
      _searchType = searchType;
      _similarVerses = references;
      await _reloadParallelVerses();
      _notify();
    });
  }

  Future<void> reloadParallelVerses() {
    return _commands.run(() async {
      await _reloadParallelVerses();
      _notify();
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
      _selectedBibles = selected;
      await _reloadParallelVerses();
      await _refreshAvailableBibles();
      _notify();
    });
  }

  Future<void> _refreshAvailableBibles() async {
    try {
      final bibles = await _resourceService.getResourcesByType(
        ResourceType.bible,
      );
      _availableBibles = bibles;
    } catch (e) {
      debugPrint('Error loading available bible translations: $e');
    }
  }

  Future<void> _reloadParallelVerses() async {
    final removedBibles = _translationDbs.keys
        .where((id) => !_selectedBibles.contains(id))
        .toList();
    for (final id in removedBibles) {
      await _translationDbs[id]?.close();
      _translationDbs.remove(id);
      _parallelVerseCache.remove(id);
      _translationDirections.remove(id);
    }

    final references = _similarVerses;
    if (references.isEmpty) return;

    for (final bibleId in _selectedBibles) {
      try {
        if (!_translationDbs.containsKey(bibleId)) {
          if (await _resourceService.resourceExists(
            ResourceType.bible,
            bibleId,
          )) {
            final path = await _resourceService.getResourceLocalPath(
              ResourceType.bible,
              bibleId,
            );
            _translationDbs[bibleId] = await BibleDatabase.open(path);
          }
        }

        if (!_translationDirections.containsKey(bibleId)) {
          final language = await _resourceService.getLanguageForResource(
            ResourceType.bible,
            bibleId,
          );
          _translationDirections[bibleId] =
              language?.textDirection.toTextDirection ?? TextDirection.ltr;
        }

        final db = _translationDbs[bibleId];
        if (db != null) {
          _parallelVerseCache[bibleId] = await db.getVerses(references);
        }
      } catch (e) {
        debugPrint('Error loading parallel verses for $bibleId: $e');
      }
    }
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

  bool _disposed = false;
  Future<void>? _disposal;

  void _notify() {
    if (_disposed) return;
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
