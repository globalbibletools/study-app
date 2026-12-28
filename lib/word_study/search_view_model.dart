import 'dart:async';
import 'dart:math' as math;

import 'package:database_builder/database_builder.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/design/components/windowed_list.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/ui/common/resource_language_text_direction.dart';
import 'package:gbt/word_study/ui/verse_results_list.dart';

sealed class SearchState {
  const SearchState();
}

class SearchIdle extends SearchState {
  const SearchIdle();
}

class SearchSearching extends SearchState {
  const SearchSearching({
    required this.searchPhrase,
    required this.searchWords,
  });

  final String searchPhrase;
  final List<String> searchWords;
}

class VerseSearchResults extends SearchState {
  const VerseSearchResults({
    required this.searchPhrase,
    required this.searchWords,
    required this.count,
    required this.loader,
  });

  final String searchPhrase;
  final List<String> searchWords;
  final int count;
  final WindowedListLoader<VerseResult> loader;
}

class SearchViewModel extends ChangeNotifier {
  final _hebrewGreekDb = getIt<HebrewGreekDatabase>();
  final _glossRepository = getIt<GlossRepository>();
  final _settings = getIt<SettingsRepository>();
  final _commands = SerialQueue();
  final _candidates = ValueNotifier<List<String>>(const []);

  TextDirection _glossTextDirection = TextDirection.ltr;
  TextDirection get glossTextDirection => _glossTextDirection;

  String get glossLangCode => _settings.glossLang.value;

  SearchViewModel() {
    _settings.glossLang.addListener(_onGlossLangChanged);
    unawaited(_refreshGlossTextDirection());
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

  SearchState _state = const SearchIdle();
  SearchState get state => _state;

  ValueListenable<List<String>> get candidates => _candidates;

  int _searchGeneration = 0;
  int _candidateGeneration = 0;

  Future<void> updateCandidates(TextEditingValue value) async {
    try {
      await searchWordPrefixAtCursor(value);
    } on SerialQueueClosed {
      return;
    } catch (error, stackTrace) {
      log.error(
        'Error loading word candidates',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> searchWordPrefixAtCursor(TextEditingValue value) {
    final prefix = _getWordAtCursor(value);

    if (prefix == null) {
      _candidateGeneration++;
      _setCandidates(const []);
      return Future.value();
    }

    final generation = ++_candidateGeneration;
    return _commands.run(() async {
      if (_disposed || generation != _candidateGeneration) return;
      final results = await _hebrewGreekDb.getWordsStartingWith(
        prefix,
        limit: 3,
      );
      if (_disposed || generation != _candidateGeneration) return;
      _setCandidates(results);
    });
  }

  String? _getWordAtCursor(TextEditingValue value) {
    final (wordStart, wordEnd) = _getWordRangeAtCursor(value);
    final text = value.text;

    if (wordStart < wordEnd) {
      return text.substring(wordStart, wordEnd);
    }

    return null;
  }

  (int start, int end) _getWordRangeAtCursor(TextEditingValue value) {
    final cursorPos = value.selection.baseOffset;

    // If there is a selection, don't look for the word
    if (!value.selection.isCollapsed) {
      return (cursorPos, cursorPos);
    }

    const space = ' ';
    final text = value.text;

    if (cursorPos < 0 || cursorPos > text.length || text.isEmpty) {
      return (cursorPos, cursorPos);
    }

    var wordStart = cursorPos;
    var wordEnd = cursorPos;

    for (var i = wordEnd; i < text.length; i++) {
      if (text[i] == space) break;
      wordEnd = i + 1;
    }

    for (var i = wordStart - 1; i >= 0; i--) {
      if (text[i] == space) break;
      wordStart = i;
    }

    return (wordStart, wordEnd);
  }

  TextEditingValue replaceWordAtCursor(TextEditingValue value, String word) {
    final (start, end) = _getWordRangeAtCursor(value);
    final newText = value.text.replaceRange(start, end, word);
    final finalText = fixFinalForms(newText);
    final newCursorOffset = start + word.length;
    return TextEditingValue(
      text: finalText,
      selection: TextSelection.collapsed(offset: newCursorOffset),
    );
  }

  void submitSearch(String searchPhrase) {
    clearCandidateList();
    unawaited(_search(searchPhrase));
  }

  Future<void> _search(String searchPhrase) async {
    try {
      await searchVerses(searchPhrase);
    } on SerialQueueClosed {
      return;
    }
  }

  /// Updates the search state with verses that contain an exact match for all
  /// normalized words.
  ///
  /// If the [searchPhrase] contains spaces, then each word in the phrase must
  /// be somewhere in the verse.
  Future<void> searchVerses(String searchPhrase) {
    final generation = ++_searchGeneration;
    return _commands.run(() => _performSearch(searchPhrase, generation));
  }

  Future<void> _performSearch(String searchPhrase, int generation) async {
    if (_disposed || generation != _searchGeneration) return;

    final normalizedPhrase = normalizeHebrewGreek(searchPhrase);
    final searchWords = List<String>.unmodifiable(normalizedPhrase.split(' '));
    _setState(() {
      _state = SearchSearching(
        searchPhrase: searchPhrase,
        searchWords: searchWords,
      );
    });

    final int count;
    try {
      count = await _hebrewGreekDb.countSearchVersesByNormalizedWords(
        searchWords,
      );
    } catch (error, stackTrace) {
      log.error(
        'Error searching verses for $searchPhrase',
        error: error,
        stackTrace: stackTrace,
      );
      if (!_disposed && generation == _searchGeneration) {
        _setState(() {
          _state = const SearchIdle();
        });
      }
      return;
    }

    if (_disposed || generation != _searchGeneration) return;
    _setState(() {
      _state = VerseSearchResults(
        searchPhrase: searchPhrase,
        searchWords: searchWords,
        count: count,
        loader: _buildLoader(searchWords, count),
      );
    });
  }

  WindowedListLoader<VerseResult> _buildLoader(
    List<String> searchWords,
    int totalCount,
  ) {
    final words = List<String>.unmodifiable(searchWords);
    return ({
      required int? cursor,
      required int limit,
      required WindowedListDirection direction,
    }) => _loadPage(
      words,
      totalCount,
      cursor: cursor,
      limit: limit,
      direction: direction,
    );
  }

  int _clampOffset(int value, int total) {
    if (value < 0) return 0;
    if (value > total) return total;
    return value;
  }

  Future<WindowedListPage<VerseResult>> _loadPage(
    List<String> searchWords,
    int total, {
    required int? cursor,
    required int limit,
    required WindowedListDirection direction,
  }) async {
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

    final references = await _hebrewGreekDb.searchVersesByNormalizedWordsPage(
      searchWords,
      offset: start,
      limit: end - start,
    );
    final wordsByReference = await Future.wait(
      references.map((reference) => _hebrewGreekDb.wordsForVerse(reference)),
    );
    final highlightedWords = searchWords.toSet();
    final results = <VerseResult>[];
    for (var i = 0; i < references.length; i++) {
      final reference = references[i];
      final words = wordsByReference[i];
      final highlightedWordIds = {
        for (final word in words)
          if (highlightedWords.contains(normalizeHebrewGreek(word.text)))
            word.id,
      };
      results.add(
        VerseResult(
          reference: reference,
          words: words,
          highlightedWordIds: highlightedWordIds,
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

  Future<void> saveDirection(TextDirection textDirection) async {
    final isHebrew = textDirection == TextDirection.rtl;
    await _settings.isHebrewSearch.set(isHebrew);
  }

  TextDirection savedTextDirection() {
    final isHebrew = _settings.isHebrewSearch.value;
    return isHebrew ? TextDirection.rtl : TextDirection.ltr;
  }

  void clearCandidateList() {
    _candidateGeneration++;
    _setCandidates(const []);
  }

  void clearSearch() {
    _searchGeneration++;
    clearCandidateList();
    if (_state is! SearchIdle) {
      _setState(() {
        _state = const SearchIdle();
      });
    }
  }

  bool shouldUseSystemKeyboard() {
    return _settings.shouldUseSystemKeyboard.value;
  }

  Future<void> setUseSystemKeyboard(bool value) async {
    await _settings.shouldUseSystemKeyboard.set(value);
  }

  bool _disposed = false;

  void _setState(VoidCallback fn) {
    if (_disposed) return;
    fn();
    notifyListeners();
  }

  void _setCandidates(List<String> next) {
    if (_disposed || listEquals(_candidates.value, next)) return;
    _candidates.value = List.unmodifiable(next);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _settings.glossLang.removeListener(_onGlossLangChanged);
    unawaited(() async {
      await _commands.close();
      _candidates.dispose();
      super.dispose();
    }());
  }
}
