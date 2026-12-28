import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/reader/hebrew_greek_window_view_model.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/service_locator.dart';

class _FakeHebrewGreekDatabase implements HebrewGreekDatabase {
  final requested = <(int, int)>[];
  final gates = <(int, int), List<Completer<List<HebrewGreekWord>>>>{};
  final failing = <(int, int)>{};

  @override
  Future<List<HebrewGreekWord>> getChapter(int bookId, int chapter) async {
    requested.add((bookId, chapter));
    if (failing.contains((bookId, chapter))) {
      throw StateError('chapter load failed');
    }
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

HebrewGreekWindowViewModel _createWindow({int evictionRadius = 3}) {
  return HebrewGreekWindowViewModel(
    initialReference: const Reference(bookId: 1, chapter: 5, verse: 1),
    evictionRadius: evictionRadius,
  );
}

List<int> _chapters(HebrewGreekWindowViewModel vm) => [
  for (final chapter in vm.chapters) chapter.key.chapter,
];

ChapterWindowKey _key(int chapter) => ChapterWindowKey(
  sourceId: HebrewGreekWindowViewModel.hebrewGreekSourceId,
  bookId: 1,
  chapter: chapter,
);

LoadedChapter<List<HebrewGreekWord>>? _chapter(
  HebrewGreekWindowViewModel vm,
  int chapter,
) {
  final key = _key(chapter);
  for (final loaded in vm.chapters) {
    if (loaded.key == key) return loaded;
  }
  return null;
}

void main() {
  late _FakeHebrewGreekDatabase database;

  setUp(() {
    database = _FakeHebrewGreekDatabase();
    getIt.registerSingleton<BibleNavigation>(_navigation());
    getIt.registerSingleton<HebrewGreekDatabase>(database);
  });

  tearDown(() async {
    await getIt.reset();
  });

  test('constructor seeds exactly the initial chapter', () async {
    final vm = _createWindow();
    addTearDown(vm.dispose);

    expect(vm.chapters, isEmpty);
    expect(vm.seedState.isLoading, isTrue);
    expect(vm.seedState.targetKey, _key(5));
    expect(vm.leadingState.isIdle, isTrue);
    expect(vm.trailingState.isIdle, isTrue);

    await vm.idle;

    expect(_chapters(vm), [5]);
    expect(
      vm.chapters.every((chapter) => chapter.key.sourceId == 'hebrew_greek'),
      isTrue,
    );
    expect(vm.chapters.every((chapter) => chapter.content.isNotEmpty), isTrue);
    expect(vm.seedState.isIdle, isTrue);
    expect(vm.leadingState.isIdle, isTrue);
    expect(vm.trailingState.isIdle, isTrue);
  });

  test('extends leading and trailing chapters', () async {
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;

    vm.extendTrailing();
    await vm.idle;
    expect(_chapters(vm), [5, 6]);
    expect(database.requested, contains((1, 6)));

    vm.extendLeading();
    await vm.idle;
    expect(_chapters(vm), [4, 5, 6]);
    expect(database.requested, contains((1, 4)));
  });

  test('ensure evicts beyond radius and stays quiet otherwise', () async {
    final vm = _createWindow(evictionRadius: 1);
    addTearDown(vm.dispose);
    await vm.idle;

    vm.extendTrailing();
    await vm.idle;
    vm.extendTrailing();
    await vm.idle;
    vm.extendLeading();
    await vm.idle;
    vm.extendLeading();
    await vm.idle;
    expect(_chapters(vm), [3, 4, 5, 6, 7]);

    var notifications = 0;
    vm.addListener(() => notifications++);

    vm.ensure(const Reference(bookId: 1, chapter: 5, verse: 9));
    expect(_chapters(vm), [4, 5, 6]);
    expect(notifications, 1);
    expect(vm.currentChapter.chapter, 5);
    expect(vm.currentChapter.verse, 1);

    vm.ensure(const Reference(bookId: 1, chapter: 5, verse: 1));
    expect(_chapters(vm), [4, 5, 6]);
    expect(notifications, 1);
  });

  test('ensure out of range resets and seeds the target chapter', () async {
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;
    vm.extendTrailing();
    await vm.idle;
    expect(_chapters(vm), [5, 6]);

    vm.ensure(const Reference(bookId: 1, chapter: 9, verse: 1));

    expect(vm.chapters, isEmpty);
    expect(vm.seedState.isLoading, isTrue);
    expect(vm.seedState.targetKey, _key(9));
    expect(vm.trailingState.isIdle, isTrue);
    expect(vm.leadingState.isIdle, isTrue);

    await vm.idle;
    expect(_chapters(vm), [9]);
  });

  test(
    'stale Hebrew/Greek loads do not overwrite fresh chapter state',
    () async {
      final gate = Completer<List<HebrewGreekWord>>();
      database.gates[(1, 5)] = [gate];
      final vm = _createWindow();
      addTearDown(vm.dispose);
      await pumpEventQueue();

      vm.ensure(const Reference(bookId: 1, chapter: 9, verse: 1));
      vm.ensure(const Reference(bookId: 1, chapter: 5, verse: 1));

      gate.complete([_word(1, 5, 99)]);
      await vm.idle;

      final words = _chapter(vm, 5)!.content;
      expect(words.single.reference.verse, 1);
      expect(_chapters(vm), [5]);
    },
  );

  test('edge failure enters error and retry recovers', () async {
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;

    database.failing.add((1, 6));
    vm.extendTrailing();
    await vm.idle;

    expect(_chapters(vm), [5]);
    expect(vm.trailingState.hasError, isTrue);
    expect(vm.trailingState.targetKey, _key(6));
    expect(vm.trailingState.error, isA<StateError>());

    database.failing.remove((1, 6));
    vm.retry();
    await vm.idle;

    expect(vm.trailingState.isIdle, isTrue);
    expect(_chapters(vm), [5, 6]);
  });
}
