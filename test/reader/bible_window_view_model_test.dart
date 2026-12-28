import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/data/bible_repository.dart';
import 'package:gbt/reader/bible_window_view_model.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart';

import '../fixtures/fake_bible_repository.dart';
import '../fixtures/fake_resource_service.dart';

class _ChapterFailingBibleRepository extends FakeBibleRepository {
  _ChapterFailingBibleRepository({super.linesByBible});

  final failingChapters = <(String, int, int)>{};

  @override
  Future<List<UsfmLine>> getChapter(
    String bibleId,
    int bookId,
    int chapter,
  ) async {
    if (failingChapters.contains((bibleId, bookId, chapter))) {
      throw ResourceMissingException(ResourceType.bible, bibleId);
    }
    return super.getChapter(bibleId, bookId, chapter);
  }
}

UsfmLine _line(String text) =>
    UsfmLine(bookChapterVerse: 1001001, text: text, format: ParagraphFormat.p);

BibleNavigation _navigation() => BibleNavigation.withCounts({
  for (var chapter = 1; chapter <= 20; chapter++) (1, chapter): 3,
  for (var chapter = 1; chapter <= 3; chapter++) (2, chapter): 3,
});

BibleWindowViewModel _createWindow({
  int evictionRadius = 3,
  String bibleId = 'first',
  int initialBookId = 1,
  int initialChapter = 5,
}) {
  return BibleWindowViewModel(
    bibleId: bibleId,
    initialReference: Reference(
      bookId: initialBookId,
      chapter: initialChapter,
      verse: 1,
    ),
    evictionRadius: evictionRadius,
  );
}

List<int> _chapters(BibleWindowViewModel vm) => [
  for (final chapter in vm.chapters) chapter.key.chapter,
];

List<(int, int)> _chapterIds(BibleWindowViewModel vm) => [
  for (final chapter in vm.chapters) (chapter.key.bookId, chapter.key.chapter),
];

ChapterWindowKey _key(
  int chapter, {
  int bookId = 1,
  String bibleId = 'first',
}) => ChapterWindowKey(sourceId: bibleId, bookId: bookId, chapter: chapter);

LoadedChapter<BibleChapterContent>? _chapter(
  BibleWindowViewModel vm,
  int chapter, {
  int bookId = 1,
  String bibleId = 'first',
}) {
  final key = _key(chapter, bookId: bookId, bibleId: bibleId);
  for (final loaded in vm.chapters) {
    if (loaded.key == key) return loaded;
  }
  return null;
}

void main() {
  late _ChapterFailingBibleRepository repository;
  late FakeResourceService resourceService;

  setUp(() {
    repository = _ChapterFailingBibleRepository(
      linesByBible: {
        'first': [_line('first')],
        'second': [_line('second')],
      },
    );
    resourceService = FakeResourceService();
    getIt.registerSingleton<BibleNavigation>(_navigation());
    getIt.registerSingleton<BibleRepository>(repository);
    getIt.registerSingleton<ResourceService>(resourceService);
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
    expect(vm.currentChapter.chapter, 5);
    expect(vm.currentChapter.verse, 1);

    await vm.idle;

    expect(_chapters(vm), [5]);
    expect(vm.seedState.isIdle, isTrue);
    expect(vm.leadingState.isIdle, isTrue);
    expect(vm.trailingState.isIdle, isTrue);
    expect(vm.currentChapter.chapter, 5);
    expect(_chapter(vm, 5)!.content.lines.first.text, 'first');
  });

  test('extendTrailing appends the next chapter across books', () async {
    final vm = _createWindow(initialChapter: 20);
    addTearDown(vm.dispose);
    await vm.idle;

    vm.extendTrailing();
    expect(vm.trailingState.isLoading, isTrue);
    expect(vm.trailingState.targetKey, _key(1, bookId: 2));
    await vm.idle;

    expect(_chapterIds(vm), [(1, 20), (2, 1)]);
    expect(vm.trailingState.isIdle, isTrue);
  });

  test('extendLeading prepends the previous chapter across books', () async {
    final vm = _createWindow(initialBookId: 2, initialChapter: 1);
    addTearDown(vm.dispose);
    await vm.idle;

    vm.extendLeading();
    expect(vm.leadingState.isLoading, isTrue);
    expect(vm.leadingState.targetKey, _key(20, bookId: 1));
    await vm.idle;

    expect(_chapterIds(vm), [(1, 20), (2, 1)]);
    expect(vm.leadingState.isIdle, isTrue);
  });

  test('extending while the edge is loading is a no-op', () async {
    final gate = Completer<List<UsfmLine>>();
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;

    repository.gates.add(gate);
    vm.extendTrailing();
    expect(vm.trailingState.isLoading, isTrue);
    final requests = repository.requestedBibleIds.length;

    vm.extendTrailing();
    expect(vm.trailingState.isLoading, isTrue);
    expect(repository.requestedBibleIds.length, requests);

    gate.complete([_line('next')]);
    await vm.idle;

    expect(_chapters(vm), [5, 6]);
    expect(_chapter(vm, 6)!.content.lines.first.text, 'next');
  });

  test('extending at the start or end of scripture stays idle', () async {
    final start = _createWindow(initialChapter: 1);
    addTearDown(start.dispose);
    await start.idle;

    start.extendLeading();
    await start.idle;
    expect(start.leadingState.isIdle, isTrue);
    expect(_chapterIds(start), [(1, 1)]);

    final end = _createWindow(initialBookId: 2, initialChapter: 3);
    addTearDown(end.dispose);
    await end.idle;

    end.extendTrailing();
    await end.idle;
    expect(end.trailingState.isIdle, isTrue);
    expect(_chapterIds(end), [(2, 3)]);
  });

  test(
    'ensure in range updates the center without notifying on no eviction',
    () async {
      final vm = _createWindow(evictionRadius: 2);
      addTearDown(vm.dispose);
      await vm.idle;

      vm.extendTrailing();
      await vm.idle;
      vm.extendLeading();
      await vm.idle;
      expect(_chapters(vm), [4, 5, 6]);

      var notifications = 0;
      vm.addListener(() => notifications++);

      vm.ensure(const Reference(bookId: 1, chapter: 6, verse: 4));

      expect(vm.currentChapter.chapter, 6);
      expect(vm.currentChapter.verse, 1);
      expect(_chapters(vm), [4, 5, 6]);
      expect(notifications, 0);
    },
  );

  test('ensure in range evicts beyond radius from both ends once', () async {
    final vm = _createWindow(evictionRadius: 1);
    addTearDown(vm.dispose);
    await vm.idle;

    for (var i = 0; i < 2; i++) {
      vm.extendTrailing();
      await vm.idle;
    }
    for (var i = 0; i < 2; i++) {
      vm.extendLeading();
      await vm.idle;
    }
    expect(_chapters(vm), [3, 4, 5, 6, 7]);

    var notifications = 0;
    vm.addListener(() => notifications++);

    vm.ensure(const Reference(bookId: 1, chapter: 5, verse: 3));

    expect(_chapters(vm), [4, 5, 6]);
    expect(notifications, 1);

    vm.ensure(const Reference(bookId: 1, chapter: 5, verse: 1));
    expect(_chapters(vm), [4, 5, 6]);
    expect(notifications, 1);
  });

  test('ensure out of range resets and seeds the target chapter', () async {
    final gate = Completer<List<UsfmLine>>();
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;

    repository.gates.add(gate);
    vm.extendTrailing();
    await pumpEventQueue();
    expect(vm.trailingState.isLoading, isTrue);

    vm.ensure(const Reference(bookId: 1, chapter: 9, verse: 2));

    expect(vm.chapters, isEmpty);
    expect(vm.seedState.isLoading, isTrue);
    expect(vm.seedState.targetKey, _key(9));
    expect(vm.leadingState.isIdle, isTrue);
    expect(vm.trailingState.isIdle, isTrue);
    expect(vm.currentChapter.chapter, 9);
    expect(vm.currentChapter.verse, 1);

    gate.complete([_line('stale')]);
    await vm.idle;

    expect(_chapters(vm), [9]);
    expect(_chapter(vm, 6), isNull);
    expect(vm.seedState.isIdle, isTrue);
  });

  test(
    'stale loads from an abandoned window do not overwrite fresh state',
    () async {
      final gate = Completer<List<UsfmLine>>();
      repository.gates.add(gate);
      final vm = _createWindow();
      addTearDown(vm.dispose);
      await pumpEventQueue();

      vm.ensure(const Reference(bookId: 1, chapter: 9, verse: 1));
      vm.ensure(const Reference(bookId: 1, chapter: 5, verse: 1));

      gate.complete([_line('stale')]);
      await vm.idle;

      final loaded = _chapter(vm, 5)!;
      expect(loaded.content.lines.first.text, 'first');
      expect(
        vm.chapters
            .expand((chapter) => chapter.content.lines)
            .map((line) => line.text),
        isNot(contains('stale')),
      );
      expect(_chapters(vm), [5]);
    },
  );

  test(
    'disposing during an in-flight load settles without notifying',
    () async {
      final gate = Completer<List<UsfmLine>>();
      repository.gates.add(gate);
      final vm = _createWindow();
      await pumpEventQueue();

      var notifications = 0;
      vm.addListener(() => notifications++);
      vm.dispose();

      gate.complete([_line('stale')]);
      await vm.idle;

      expect(notifications, 0);
    },
  );

  test('acquisition failure with an empty window surfaces at seed', () async {
    repository.isMissing = (bibleId) => bibleId == 'missing';
    final vm = _createWindow(bibleId: 'missing');
    addTearDown(vm.dispose);
    await vm.idle;

    expect(vm.chapters, isEmpty);
    expect(vm.seedState.hasError, isTrue);
    expect(vm.seedState.targetKey, _key(5, bibleId: 'missing'));
    expect(vm.seedState.error, isA<ResourceAcquisitionFailedException>());
    expect(vm.leadingState.isIdle, isTrue);
    expect(vm.trailingState.isIdle, isTrue);
  });

  test('seed failure shows in seedState and retry recovers', () async {
    repository.failingChapters.add(('first', 1, 5));
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;

    expect(vm.chapters, isEmpty);
    expect(vm.seedState.hasError, isTrue);
    expect(vm.seedState.targetKey, _key(5));
    expect(vm.seedState.error, isA<ResourceAcquisitionFailedException>());

    repository.failingChapters.remove(('first', 1, 5));
    vm.retry();
    await vm.idle;

    expect(vm.seedState.isIdle, isTrue);
    expect(_chapters(vm), [5]);
    expect(_chapter(vm, 5)!.content.lines.first.text, 'first');
  });

  test('failure loading the next chapter stays at trailing edge', () async {
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;

    repository.failingChapters.add(('first', 1, 6));
    vm.extendTrailing();
    await vm.idle;

    expect(_chapters(vm), [5]);
    expect(vm.trailingState.hasError, isTrue);
    expect(vm.trailingState.targetKey, _key(6));
    expect(vm.trailingState.error, isA<ResourceAcquisitionFailedException>());
    expect(vm.leadingState.isIdle, isTrue);

    final requests = repository.requestedBibleIds.length;
    vm.ensure(const Reference(bookId: 1, chapter: 5, verse: 2));
    await vm.idle;
    expect(vm.trailingState.hasError, isTrue);
    expect(repository.requestedBibleIds.length, requests);

    repository.failingChapters.remove(('first', 1, 6));
    vm.retry();
    await vm.idle;

    expect(vm.trailingState.isIdle, isTrue);
    expect(_chapters(vm), [5, 6]);
  });

  test('retry re-enqueues failed edges only', () async {
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;

    repository.failingChapters.add(('first', 1, 4));
    vm.extendLeading();
    await vm.idle;
    expect(vm.leadingState.hasError, isTrue);

    vm.extendTrailing();
    await vm.idle;
    expect(_chapters(vm), [5, 6]);
    final trailingLoads = repository.loadCounts[(1, 6)];

    repository.failingChapters.remove(('first', 1, 4));
    vm.retry();
    await vm.idle;

    expect(vm.leadingState.isIdle, isTrue);
    expect(_chapters(vm), [4, 5, 6]);
    expect(repository.loadCounts[(1, 6)], trailingLoads);
  });

  test('ignores invalid chapter references', () async {
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;

    vm.ensure(const Reference(bookId: 1, chapter: 99, verse: 1));

    expect(_chapters(vm), [5]);
    expect(vm.currentChapter.chapter, 5);
  });
}
