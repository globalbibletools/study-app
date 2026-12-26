import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/reader/hebrew_greek_window_view_model.dart';
import 'package:gbt/services/hebrew_greek/database.dart';

class _FakeHebrewGreekDatabase implements HebrewGreekDatabase {
  final requested = <(int, int)>[];
  final gates = <(int, int), List<Completer<List<HebrewGreekWord>>>>{};

  @override
  Future<List<HebrewGreekWord>> getChapter(int bookId, int chapter) async {
    requested.add((bookId, chapter));
    final pending = gates[(bookId, chapter)];
    if (pending != null && pending.isNotEmpty) {
      return pending.removeAt(0).future;
    }
    return [_word(bookId, chapter, 1)];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

HebrewGreekWord _word(int bookId, int chapter, int verse) => HebrewGreekWord(
  id: '$bookId-$chapter-$verse',
  reference: Reference(bookId: bookId, chapter: chapter, verse: verse),
  text: 'word $chapter:$verse',
);

BibleNavigation _navigation() => BibleNavigation.withCounts({
  for (var chapter = 1; chapter <= 20; chapter++) (1, chapter): 3,
});

HebrewGreekWindowViewModel _createWindow(_FakeHebrewGreekDatabase db) {
  return HebrewGreekWindowViewModel(
    database: db,
    bibleNavigation: _navigation(),
    initialReference: const Reference(bookId: 1, chapter: 5, verse: 1),
  );
}

List<int> _chapters(HebrewGreekWindowViewModel vm) => [
  for (final key in vm.windowChapters) key.chapter,
];

ChapterWindowKey _key(int chapter) => ChapterWindowKey(
  sourceId: HebrewGreekWindowViewModel.hebrewGreekSourceId,
  bookId: 1,
  chapter: chapter,
);

void main() {
  late _FakeHebrewGreekDatabase database;

  setUp(() {
    database = _FakeHebrewGreekDatabase();
  });

  test('loads a window of Hebrew/Greek chapters', () async {
    final vm = _createWindow(database);
    addTearDown(vm.dispose);
    await vm.idle;

    expect(_chapters(vm), [3, 4, 5, 6, 7]);
    expect(
      vm.windowChapters.every((key) => key.sourceId == 'hebrew_greek'),
      isTrue,
    );
    for (final entry in vm.chapters.values) {
      expect(entry.loading, isFalse);
      expect(entry.hasError, isFalse);
      expect(entry.content, isNotEmpty);
    }
  });

  test(
    'slides, evicts, and prefetches for Hebrew/Greek scroll state',
    () async {
      final vm = _createWindow(database);
      addTearDown(vm.dispose);
      await vm.idle;

      vm.updateScrollState(const Reference(bookId: 1, chapter: 6, verse: 1));
      await vm.idle;

      expect(_chapters(vm), [4, 5, 6, 7, 8]);
      expect(vm.chapters.keys, isNot(contains(_key(3))));
      expect(vm.chapters[_key(8)]!.content, isNotEmpty);
      expect(database.requested, contains((1, 8)));
    },
  );

  test(
    'stale Hebrew/Greek loads do not overwrite fresh chapter state',
    () async {
      final gate = Completer<List<HebrewGreekWord>>();
      database.gates[(1, 5)] = [gate];
      final vm = _createWindow(database);
      addTearDown(vm.dispose);
      await pumpEventQueue();

      vm.updateScrollState(const Reference(bookId: 1, chapter: 9, verse: 1));
      vm.updateScrollState(const Reference(bookId: 1, chapter: 5, verse: 1));

      gate.complete([_word(1, 5, 99)]);
      await vm.idle;

      final words = vm.chapters[_key(5)]!.content!;
      expect(words.single.reference.verse, 1);
    },
  );
}
