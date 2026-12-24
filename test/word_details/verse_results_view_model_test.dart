import 'dart:async';
import 'dart:ui' show TextDirection;

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/word_details/verse_results_view_model.dart';

Reference _ref(int verse) => Reference(bookId: 8, chapter: 4, verse: verse);

Future<List<HebrewGreekWord>> _words(Reference reference) async => [
  HebrewGreekWord(
    id: 'w-${reference.verse}',
    reference: reference,
    text: 'דָּוִד',
    strongsCode: 'H1732',
  ),
];

VerseResultsViewModel _viewModel(VerseResultsLoader loader) {
  return VerseResultsViewModel(
    loader: loader,
    wordsForReference: _words,
    highlightPredicate: (word) => word.strongsCode == 'H1732',
    textDirection: TextDirection.rtl,
  );
}

void main() {
  test('full list loader pages a full query once by cursor', () async {
    var calls = 0;
    final references = [for (var verse = 1; verse <= 5; verse++) _ref(verse)];
    final loader = fullListVerseResultsLoader(() async {
      calls++;
      return references;
    }, pageSize: 2);

    final first = await loader(null);
    expect(first.references, references.sublist(0, 2));
    expect(first.nextCursor, 2);

    final second = await loader(first.nextCursor);
    expect(second.references, references.sublist(2, 4));
    expect(second.nextCursor, 4);

    final third = await loader(second.nextCursor);
    expect(third.references, references.sublist(4, 5));
    expect(third.nextCursor, isNull);

    expect(calls, 1);
  });

  test('full list loader retries after a query failure', () async {
    var calls = 0;
    final loader = fullListVerseResultsLoader(() async {
      calls++;
      if (calls == 1) throw StateError('query failure');
      return [_ref(1)];
    });

    await expectLater(loader(null), throwsA(isA<StateError>()));
    final page = await loader(null);

    expect(page.references, [_ref(1)]);
    expect(page.nextCursor, isNull);
    expect(calls, 2);
  });

  test('loads pages until end and does not request past end', () async {
    final cursors = <int?>[];
    final viewModel = _viewModel((cursor) async {
      cursors.add(cursor);
      if (cursor == null) {
        return VerseResultsPage(references: [_ref(1), _ref(2)], nextCursor: 2);
      }
      return VerseResultsPage(references: [_ref(3)], nextCursor: null);
    });
    addTearDown(viewModel.dispose);

    expect(viewModel.hasMore, isFalse);
    await viewModel.loadFirstPage();

    expect(viewModel.references, [_ref(1), _ref(2)]);
    expect(viewModel.hasMore, isTrue);

    await viewModel.loadNextPage();
    expect(viewModel.references, [_ref(1), _ref(2), _ref(3)]);
    expect(viewModel.hasMore, isFalse);

    await viewModel.loadNextPage();
    expect(cursors, [null, 2]);
  });

  test('coalesces concurrent next page loads', () async {
    final nextGate = Completer<VerseResultsPage>();
    var nextCalls = 0;
    final viewModel = _viewModel((cursor) async {
      if (cursor == null) {
        return VerseResultsPage(references: [_ref(1), _ref(2)], nextCursor: 2);
      }
      nextCalls++;
      return nextGate.future;
    });
    addTearDown(viewModel.dispose);
    await viewModel.loadFirstPage();

    final first = viewModel.loadNextPage();
    final second = viewModel.loadNextPage();
    expect(viewModel.isLoading, isTrue);
    nextGate.complete(VerseResultsPage(references: [_ref(3)], nextCursor: 4));
    await Future.wait([first, second]);

    expect(viewModel.references, [_ref(1), _ref(2), _ref(3)]);
    expect(viewModel.isLoading, isFalse);
    expect(nextCalls, 1);
  });

  test('reloadWith replaces results and subsequent loader', () async {
    final viewModel = _viewModel((cursor) async {
      if (cursor == null) {
        return VerseResultsPage(references: [_ref(1)], nextCursor: 1);
      }
      return VerseResultsPage(references: [_ref(2)], nextCursor: null);
    });
    addTearDown(viewModel.dispose);
    await viewModel.loadFirstPage();

    final replacementCursors = <int?>[];
    await viewModel.reloadWith((cursor) async {
      replacementCursors.add(cursor);
      if (cursor == null) {
        return VerseResultsPage(references: [_ref(8)], nextCursor: 1);
      }
      return VerseResultsPage(references: [_ref(9)], nextCursor: null);
    });

    expect(viewModel.references, [_ref(8)]);
    await viewModel.loadNextPage();
    expect(viewModel.references, [_ref(8), _ref(9)]);
    expect(replacementCursors, [null, 1]);
  });

  test(
    'setTextDirection updates direction and notifies only on change',
    () async {
      final viewModel = _viewModel(
        (cursor) async =>
            const VerseResultsPage(references: [], nextCursor: null),
      );
      addTearDown(viewModel.dispose);
      var notifications = 0;
      viewModel.addListener(() => notifications++);

      expect(viewModel.textDirection, TextDirection.rtl);

      viewModel.setTextDirection(TextDirection.rtl);
      expect(notifications, 0);

      viewModel.setTextDirection(TextDirection.ltr);
      expect(viewModel.textDirection, TextDirection.ltr);
      expect(notifications, 1);
    },
  );

  test('in-flight next page after dispose does not notify', () async {
    final gate = Completer<VerseResultsPage>();
    final viewModel = _viewModel((cursor) async {
      if (cursor == null) {
        return VerseResultsPage(references: [_ref(1)], nextCursor: 1);
      }
      return gate.future;
    });
    await viewModel.loadFirstPage();

    final pending = viewModel.loadNextPage();
    var notifications = 0;
    viewModel.addListener(() => notifications++);
    viewModel.dispose();
    gate.complete(VerseResultsPage(references: [_ref(2)], nextCursor: null));
    await pending;

    expect(notifications, 0);
  });
}
