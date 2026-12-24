import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/word_details/verse_results_loader.dart';

Reference _ref(int verse) => Reference(bookId: 8, chapter: 4, verse: verse);

HebrewGreekWord _word(Reference reference) => HebrewGreekWord(
  id: 'w-${reference.verse}',
  reference: reference,
  text: 'דָּוִד',
  strongsCode: 'H1732',
);

VerseResult _result(Reference reference) => VerseResult(
  reference: reference,
  words: [_word(reference)],
  highlightedWordIds: {'w-${reference.verse}'},
);

void main() {
  test('pages a full query once by cursor', () async {
    var queryCalls = 0;
    final loaded = <Reference>[];
    final references = [for (var verse = 1; verse <= 5; verse++) _ref(verse)];
    final loader = fullListVerseResultsLoader(
      query: () async {
        queryCalls++;
        return references;
      },
      loadResult: (reference) async {
        loaded.add(reference);
        return _result(reference);
      },
      pageSize: 2,
    );

    final first = await loader(null);
    expect(first.results.map((r) => r.reference), references.sublist(0, 2));
    expect(first.nextCursor, 2);
    expect(loaded, references.sublist(0, 2));

    final second = await loader(first.nextCursor);
    expect(second.results.map((r) => r.reference), references.sublist(2, 4));
    expect(second.nextCursor, 4);
    expect(loaded, references.sublist(0, 4));

    final third = await loader(second.nextCursor);
    expect(third.results.map((r) => r.reference), references.sublist(4, 5));
    expect(third.nextCursor, isNull);
    expect(loaded, references);

    expect(queryCalls, 1);
  });

  test('returns an empty end page past the last reference', () async {
    final loader = fullListVerseResultsLoader(
      query: () async => [_ref(1)],
      loadResult: (reference) async => _result(reference),
    );

    final page = await loader(1);

    expect(page.results, isEmpty);
    expect(page.nextCursor, isNull);
  });

  test('retries after a query failure', () async {
    var calls = 0;
    final loader = fullListVerseResultsLoader(
      query: () async {
        calls++;
        if (calls == 1) throw StateError('query failure');
        return [_ref(1)];
      },
      loadResult: (reference) async => _result(reference),
    );

    await expectLater(loader(null), throwsA(isA<StateError>()));
    final page = await loader(null);

    expect(page.results.single.reference, _ref(1));
    expect(page.nextCursor, isNull);
    expect(calls, 2);
  });
}
