import 'dart:math' as math;

import 'package:database_builder/database_builder.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gbt/design/components/windowed_list.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/word_study/ui/components/verse_results_list.dart';

class SearchPageManager {
  final candidatesNotifier = ValueNotifier<List<String>>([]);
  final verseResultsNotifier = ValueNotifier<VerseSearchResults?>(null);
  final _hebrewGreekDb = getIt<HebrewGreekDatabase>();
  final _settings = getIt<UserSettings>();

  /// Finds a list of words from the Hebrew/Greek database that start with
  /// the given [prefix] at the cursor position.
  Future<void> searchWordPrefixAtCursor(TextEditingValue value) async {
    final prefix = _getWordAtCursor(value);

    if (prefix == null) {
      candidatesNotifier.value = [];
      return;
    }

    final results = await _hebrewGreekDb.getWordsStartingWith(prefix, limit: 3);
    candidatesNotifier.value = results;
  }

  String? _getWordAtCursor(TextEditingValue value) {
    final (wordStart, wordEnd) = _getWordRangeAtCursor(value);
    String text = value.text;

    if (wordStart < wordEnd) {
      return text.substring(wordStart, wordEnd);
    }

    return null;
  }

  (int start, int end) _getWordRangeAtCursor(TextEditingValue value) {
    int cursorPos = value.selection.baseOffset;

    // If there is a selection, don't look for the word
    if (!value.selection.isCollapsed) {
      return (cursorPos, cursorPos);
    }

    const String space = ' ';
    String text = value.text;

    if (cursorPos < 0 || cursorPos > text.length || text.isEmpty) {
      return (cursorPos, cursorPos);
    }

    int wordStart = cursorPos;
    int wordEnd = cursorPos;

    for (int i = wordEnd; i < text.length; i++) {
      if (text[i] == space) break;
      wordEnd = i + 1;
    }

    for (int i = wordStart - 1; i >= 0; i--) {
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

  /// Updates the [VerseSearchResults] with verses that contain an exact
  /// match for all normalized words.
  ///
  /// If the [searchPhrase] contains spaces, then each word in the phrase must
  /// be somewhere in the verse.
  Future<void> searchVerses(String searchPhrase) async {
    final String normalizedPhrase = normalizeHebrewGreek(searchPhrase);
    final List<String> searchWords = normalizedPhrase.split(' ');
    verseResultsNotifier.value = VerseSearchResults(
      searchPhrase: searchPhrase,
      searchWords: searchWords,
      loader: _buildLoader(searchWords),
    );
  }

  WindowedListLoader<VerseResult> _buildLoader(List<String> searchWords) {
    final words = List<String>.unmodifiable(searchWords);
    return ({
      required int? cursor,
      required int limit,
      required WindowedListDirection direction,
    }) => _loadPage(words, cursor: cursor, limit: limit, direction: direction);
  }

  int _clampOffset(int value, int total) {
    if (value < 0) return 0;
    if (value > total) return total;
    return value;
  }

  Future<WindowedListPage<VerseResult>> _loadPage(
    List<String> searchWords, {
    required int? cursor,
    required int limit,
    required WindowedListDirection direction,
  }) async {
    final total = await _hebrewGreekDb.countSearchVersesByNormalizedWords(
      searchWords,
    );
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
    await _settings.setIsHebrewSearch(isHebrew);
  }

  TextDirection savedTextDirection() {
    final isHebrew = _settings.isHebrewSearch;
    return isHebrew ? TextDirection.rtl : TextDirection.ltr;
  }

  void clearCandidateList() {
    candidatesNotifier.value = [];
  }

  void clearVerseResults() {
    verseResultsNotifier.value = null;
  }

  bool shouldUseSystemKeyboard() {
    return _settings.shouldUseSystemKeyboard;
  }

  Future<void> setUseSystemKeyboard(bool value) async {
    await _settings.setUseSystemKeyboard(value);
  }
}

class VerseSearchResults {
  VerseSearchResults({
    required this.searchPhrase,
    required this.searchWords,
    required this.loader,
  });
  final String searchPhrase;
  final List<String> searchWords;
  final WindowedListLoader<VerseResult> loader;
}
