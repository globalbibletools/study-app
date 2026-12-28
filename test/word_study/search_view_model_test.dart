import 'dart:async';

import 'package:database_builder/database_builder.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/design/components/windowed_list.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/word_study/search_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fixtures/fake_gloss_repository.dart';
import 'fakes.dart';

class _GatedSearchDatabase extends FakeWordStudyHebrewGreekDatabase {
  final _countGates = <Completer<void>>[];
  final _prefixGates = <Completer<void>>[];
  Map<String, List<String>>? prefixResults;
  int _activeCounts = 0;
  int maxActiveCounts = 0;

  Completer<void> gateNextCount() {
    final gate = Completer<void>();
    _countGates.add(gate);
    return gate;
  }

  Completer<void> gateNextPrefix() {
    final gate = Completer<void>();
    _prefixGates.add(gate);
    return gate;
  }

  @override
  Future<int> countSearchVersesByNormalizedWords(
    List<String> normalizedWords,
  ) async {
    _activeCounts++;
    if (_activeCounts > maxActiveCounts) maxActiveCounts = _activeCounts;
    try {
      if (_countGates.isNotEmpty) {
        await _countGates.removeAt(0).future;
      }
      return await super.countSearchVersesByNormalizedWords(normalizedWords);
    } finally {
      _activeCounts--;
    }
  }

  @override
  Future<List<String>> getWordsStartingWith(String prefix, {int? limit}) async {
    if (_prefixGates.isNotEmpty) {
      await _prefixGates.removeAt(0).future;
    }
    final configured = prefixResults?[prefix];
    if (configured != null) {
      if (limit != null && limit >= 0 && limit < configured.length) {
        return configured.sublist(0, limit);
      }
      return configured;
    }
    return super.getWordsStartingWith(prefix, limit: limit);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeWordStudyHebrewGreekDatabase hebrewGreekDatabase;
  late SettingsRepository settings;
  late SearchViewModel viewModel;

  void rebuildViewModel() {
    viewModel.dispose();
    viewModel = SearchViewModel();
  }

  void useDatabase(FakeWordStudyHebrewGreekDatabase database) {
    hebrewGreekDatabase = database;
    getIt.unregister<HebrewGreekDatabase>();
    getIt.registerSingleton<HebrewGreekDatabase>(database);
    rebuildViewModel();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();

    settings = SettingsRepository();
    await settings.init();
    hebrewGreekDatabase = FakeWordStudyHebrewGreekDatabase();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<HebrewGreekDatabase>(hebrewGreekDatabase);
    getIt.registerSingleton<GlossRepository>(FakeGlossRepository());
    viewModel = SearchViewModel();
  });

  tearDown(() async {
    viewModel.dispose();
    await Future<void>.delayed(Duration.zero);
    await getIt.reset();
  });

  test('starts idle with no candidates or results', () {
    expect(viewModel.state, isA<SearchIdle>());
    expect(viewModel.candidates.value, isEmpty);
  });

  test('exposes searching then results with the result count', () async {
    final gated = _GatedSearchDatabase();
    final gate = gated.gateNextCount();
    useDatabase(gated);

    final states = <SearchState>[];
    viewModel.addListener(() => states.add(viewModel.state));

    final pending = viewModel.searchVerses('דָּוִד');
    await pumpEventQueue();
    expect(viewModel.state, isA<SearchSearching>());
    expect((viewModel.state as SearchSearching).searchPhrase, 'דָּוִד');
    expect(states.whereType<VerseSearchResults>(), isEmpty);

    gate.complete();
    await pending;

    final results = viewModel.state as VerseSearchResults;
    expect(results.searchPhrase, 'דָּוִד');
    expect(results.count, 1);
    expect(results.searchWords, isNotEmpty);
    expect(states, [isA<SearchSearching>(), isA<VerseSearchResults>()]);

    await results.loader(
      cursor: null,
      limit: 25,
      direction: WindowedListDirection.forward,
    );
    expect(gated.lastSearchWords, results.searchWords);
  });

  test('serializes overlapping searches and drops the stale result', () async {
    final gated = _GatedSearchDatabase();
    final firstGate = gated.gateNextCount();
    final secondGate = gated.gateNextCount();
    useDatabase(gated);

    final results = <VerseSearchResults>[];
    viewModel.addListener(() {
      final state = viewModel.state;
      if (state is VerseSearchResults) results.add(state);
    });

    final first = viewModel.searchVerses('דָּוִד');
    await pumpEventQueue();
    expect(viewModel.state, isA<SearchSearching>());

    final second = viewModel.searchVerses('שלום');
    await pumpEventQueue();
    expect(gated.maxActiveCounts, 1);

    firstGate.complete();
    await pumpEventQueue();
    expect(gated.maxActiveCounts, 1);
    expect(viewModel.state, isA<SearchSearching>());
    expect((viewModel.state as SearchSearching).searchPhrase, 'שלום');

    secondGate.complete();
    await Future.wait([first, second]);

    expect(viewModel.state, isA<VerseSearchResults>());
    expect((viewModel.state as VerseSearchResults).searchPhrase, 'שלום');
    expect(results.map((result) => result.searchPhrase), ['שלום']);
    expect(gated.maxActiveCounts, 1);
  });

  test(
    'clearSearch abandons an in-flight search and clears candidates',
    () async {
      final gated = _GatedSearchDatabase();
      final gate = gated.gateNextCount();
      useDatabase(gated);
      hebrewGreekDatabase.wordPrefixes = ['דָּוִד', 'דָּבָר'];

      await viewModel.updateCandidates(
        const TextEditingValue(
          text: 'ד',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      final pending = viewModel.searchVerses('דָּוִד');
      await pumpEventQueue();
      expect(viewModel.state, isA<SearchSearching>());
      expect(viewModel.candidates.value, isNotEmpty);

      viewModel.clearSearch();
      expect(viewModel.state, isA<SearchIdle>());
      expect(viewModel.candidates.value, isEmpty);

      gate.complete();
      await pending;
      await pumpEventQueue();

      expect(viewModel.state, isA<SearchIdle>());
    },
  );

  test('dispose is safe with a search in flight and stops notifying', () async {
    final gated = _GatedSearchDatabase();
    final gate = gated.gateNextCount();
    useDatabase(gated);

    final pending = viewModel.searchVerses('דָּוִד');
    await pumpEventQueue();

    var notifications = 0;
    viewModel.addListener(() => notifications++);

    viewModel.dispose();
    gate.complete();
    await pending;
    await pumpEventQueue();

    expect(notifications, 0);
  });

  test('updateCandidates uses the word at the cursor', () async {
    hebrewGreekDatabase.wordPrefixes = ['דָּוִד', 'דָּבָר', 'דֶּרֶךְ'];

    await viewModel.updateCandidates(
      const TextEditingValue(
        text: 'ד',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );

    expect(hebrewGreekDatabase.lastPrefix, 'ד');
    expect(viewModel.candidates.value, hebrewGreekDatabase.wordPrefixes);
  });

  test('replaceWordAtCursor replaces the word and fixes final forms', () {
    const candidate = 'דָּוִד';
    final replaced = viewModel.replaceWordAtCursor(
      const TextEditingValue(
        text: 'שלום ד',
        selection: TextSelection.collapsed(offset: 6),
      ),
      candidate,
    );

    expect(replaced.text, 'שלום ${fixFinalForms(candidate)}');
    expect(
      replaced.selection,
      TextSelection.collapsed(offset: 5 + candidate.length),
    );
  });

  test('submitSearch starts a search and clears candidates', () async {
    hebrewGreekDatabase.wordPrefixes = ['דָּוִד'];
    await viewModel.updateCandidates(
      const TextEditingValue(
        text: 'ד',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    expect(viewModel.candidates.value, isNotEmpty);

    viewModel.submitSearch('דָּוִד');
    await pumpEventQueue();

    expect(viewModel.candidates.value, isEmpty);
    final results = viewModel.state as VerseSearchResults;
    expect(results.searchPhrase, 'דָּוִד');
  });

  test('stale candidate lookup does not overwrite newer candidates', () async {
    final gated = _GatedSearchDatabase()
      ..prefixResults = {
        'א': ['old'],
        'ב': ['new'],
      };
    final firstGate = gated.gateNextPrefix();
    final secondGate = gated.gateNextPrefix();
    useDatabase(gated);

    final first = viewModel.updateCandidates(
      const TextEditingValue(
        text: 'א',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    await pumpEventQueue();

    final second = viewModel.updateCandidates(
      const TextEditingValue(
        text: 'ב',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    await pumpEventQueue();

    firstGate.complete();
    await pumpEventQueue();
    secondGate.complete();
    await Future.wait([first, second]);
    await pumpEventQueue();

    expect(viewModel.candidates.value, ['new']);
  });

  test('loader pages forward and backward with cursors', () async {
    hebrewGreekDatabase.searchReferences = [
      for (var verse = 1; verse <= 7; verse++)
        Reference(bookId: 8, chapter: 4, verse: verse),
    ];
    await viewModel.searchVerses('דָּוִד');
    final loader = (viewModel.state as VerseSearchResults).loader;

    final first = await loader(
      cursor: null,
      limit: 3,
      direction: WindowedListDirection.forward,
    );
    expect(first.items.map((result) => result.reference.verse), [1, 2, 3]);
    expect(first.previousCursor, isNull);
    expect(first.nextCursor, 3);
    expect(first.totalCount, 7);

    final second = await loader(
      cursor: first.nextCursor,
      limit: 3,
      direction: WindowedListDirection.forward,
    );
    expect(second.items.map((result) => result.reference.verse), [4, 5, 6]);
    expect(second.previousCursor, 3);
    expect(second.nextCursor, 6);

    final last = await loader(
      cursor: second.nextCursor,
      limit: 3,
      direction: WindowedListDirection.forward,
    );
    expect(last.items.map((result) => result.reference.verse), [7]);
    expect(last.previousCursor, 6);
    expect(last.nextCursor, isNull);

    final backward = await loader(
      cursor: 4,
      limit: 3,
      direction: WindowedListDirection.backward,
    );
    expect(backward.items.map((result) => result.reference.verse), [2, 3, 4]);
    expect(backward.previousCursor, 1);
    expect(backward.nextCursor, 4);
  });

  test('loader highlights words matching normalized search words', () async {
    await viewModel.searchVerses('דָּוִד');
    final loader = (viewModel.state as VerseSearchResults).loader;

    final page = await loader(
      cursor: null,
      limit: 25,
      direction: WindowedListDirection.forward,
    );
    final result = page.items.single;
    expect(result.words.single.text, 'דָּוִד');
    expect(result.highlightedWordIds, {result.words.single.id});

    await viewModel.searchVerses('שלום');
    final otherLoader = (viewModel.state as VerseSearchResults).loader;
    final otherPage = await otherLoader(
      cursor: null,
      limit: 25,
      direction: WindowedListDirection.forward,
    );
    expect(otherPage.items.single.highlightedWordIds, isEmpty);
  });

  test('loader propagates search failures', () async {
    await viewModel.searchVerses('דָּוִד');
    hebrewGreekDatabase.throwOnSearch = true;

    final loader = (viewModel.state as VerseSearchResults).loader;
    await expectLater(
      loader(cursor: null, limit: 25, direction: WindowedListDirection.forward),
      throwsA(isA<StateError>()),
    );
  });

  test('persists direction and system keyboard settings', () async {
    await viewModel.saveDirection(TextDirection.rtl);
    expect(settings.isHebrewSearch.value, isTrue);
    expect(viewModel.savedTextDirection(), TextDirection.rtl);

    await viewModel.saveDirection(TextDirection.ltr);
    expect(settings.isHebrewSearch.value, isFalse);
    expect(viewModel.savedTextDirection(), TextDirection.ltr);

    expect(viewModel.shouldUseSystemKeyboard(), isFalse);
    await viewModel.setUseSystemKeyboard(true);
    expect(settings.shouldUseSystemKeyboard.value, isTrue);
    expect(viewModel.shouldUseSystemKeyboard(), isTrue);
  });
}
