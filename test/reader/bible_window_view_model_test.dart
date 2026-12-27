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
});

BibleWindowViewModel _createWindow({
  int windowRadius = 2,
  String bibleId = 'first',
}) {
  return BibleWindowViewModel(
    bibleId: bibleId,
    initialReference: const Reference(bookId: 1, chapter: 5, verse: 1),
    windowRadius: windowRadius,
  );
}

List<int> _chapters(BibleWindowViewModel vm) => [
  for (final chapter in vm.chapters) chapter.key.chapter,
];

ChapterWindowKey _key(int chapter, {String bibleId = 'first'}) =>
    ChapterWindowKey(sourceId: bibleId, bookId: 1, chapter: chapter);

LoadedChapter<BibleChapterContent>? _chapter(
  BibleWindowViewModel vm,
  int chapter, {
  String bibleId = 'first',
}) {
  final key = _key(chapter, bibleId: bibleId);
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

  test('loads a contiguous initial window', () async {
    final vm = _createWindow();
    addTearDown(vm.dispose);

    expect(vm.chapters, isEmpty);
    expect(vm.seedState.isLoading, isTrue);
    expect(vm.seedState.targetKey, _key(5));
    expect(vm.leadingState.isIdle, isTrue);
    expect(vm.trailingState.isIdle, isTrue);

    await vm.idle;

    expect(_chapters(vm), [3, 4, 5, 6, 7]);
    expect(vm.leadingState.isIdle, isTrue);
    expect(vm.trailingState.isIdle, isTrue);
    expect(_chapter(vm, 5)!.content.lines.first.text, 'first');
    expect(_chapter(vm, 5)!.content.textDirection, isNotNull);
  });

  test('window slides as the scroll state advances', () async {
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;

    vm.updateScrollState(const Reference(bookId: 1, chapter: 6, verse: 4));

    expect(_chapters(vm), [4, 5, 6, 7]);
    expect(vm.trailingState.isLoading, isTrue);
    expect(vm.trailingState.targetKey, _key(8));
    expect(vm.leadingState.isIdle, isTrue);
    expect(vm.scrollState.chapter, 6);
    expect(vm.scrollState.verse, 4);

    await vm.idle;

    expect(_chapters(vm), [4, 5, 6, 7, 8]);
    expect(vm.trailingState.isIdle, isTrue);
  });

  test('evicts chapters outside the window', () async {
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;

    expect(_chapter(vm, 3), isNotNull);

    vm.updateScrollState(const Reference(bookId: 1, chapter: 6, verse: 1));
    await vm.idle;

    expect(_chapter(vm, 3), isNull);
    expect(_chapters(vm), [4, 5, 6, 7, 8]);
  });

  test('prefetches ahead of the scroll direction', () async {
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;

    expect(_chapter(vm, 7), isNotNull);

    vm.updateScrollState(const Reference(bookId: 1, chapter: 6, verse: 1));
    await vm.idle;

    expect(repository.loadCounts[(1, 8)], greaterThan(0));
    expect(_chapter(vm, 8), isNotNull);

    vm.updateScrollState(const Reference(bookId: 1, chapter: 4, verse: 1));
    await vm.idle;

    expect(repository.loadCounts[(1, 2)], greaterThan(0));
    expect(_chapter(vm, 2), isNotNull);
  });

  test(
    'stale loads from an abandoned window do not overwrite fresh state',
    () async {
      final gate = Completer<List<UsfmLine>>();
      repository.gates.add(gate);
      final vm = _createWindow();
      addTearDown(vm.dispose);
      await pumpEventQueue();

      vm.updateScrollState(const Reference(bookId: 1, chapter: 9, verse: 1));
      vm.updateScrollState(const Reference(bookId: 1, chapter: 5, verse: 1));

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
      expect(_chapters(vm), [3, 4, 5, 6, 7]);
    },
  );

  test(
    'acquisition failure with an empty window surfaces at the edge',
    () async {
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
    },
  );

  test('failure loading the next chapter stays at the trailing edge', () async {
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;

    repository.failingChapters.add(('first', 1, 8));
    vm.updateScrollState(const Reference(bookId: 1, chapter: 6, verse: 1));
    await vm.idle;

    expect(_chapters(vm), [4, 5, 6, 7]);
    expect(vm.trailingState.hasError, isTrue);
    expect(vm.trailingState.targetKey, _key(8));
    expect(vm.trailingState.error, isA<ResourceAcquisitionFailedException>());
    expect(vm.leadingState.isIdle, isTrue);
  });

  test(
    'failed edge loads stay failed across window slides until retried',
    () async {
      final vm = _createWindow();
      addTearDown(vm.dispose);
      await vm.idle;

      repository.failingChapters.add(('first', 1, 8));
      vm.updateScrollState(const Reference(bookId: 1, chapter: 6, verse: 1));
      await vm.idle;

      expect(vm.trailingState.hasError, isTrue);
      expect(vm.trailingState.targetKey, _key(8));
      final requestsAfterFailure = repository.requestedBibleIds.length;

      vm.updateScrollState(const Reference(bookId: 1, chapter: 7, verse: 1));
      await vm.idle;

      expect(vm.trailingState.hasError, isTrue);
      expect(vm.trailingState.targetKey, _key(8));
      expect(repository.requestedBibleIds.length, requestsAfterFailure);

      repository.failingChapters.remove(('first', 1, 8));
      vm.retry();
      await vm.idle;

      expect(vm.trailingState.isIdle, isTrue);
      expect(_chapter(vm, 8), isNotNull);
    },
  );

  test('text direction is fetched once per window', () async {
    resourceService.language = ResourceLanguage(
      code: 'he',
      name: 'Hebrew',
      textDirection: ResourceLanguageTextDirection.rtl,
    );
    final vm = _createWindow();
    addTearDown(vm.dispose);

    expect(resourceService.languageCalls, 1);

    await vm.idle;

    expect(resourceService.languageCalls, 1);
    expect(_chapters(vm), [3, 4, 5, 6, 7]);
    expect(
      vm.chapters.every(
        (chapter) =>
            chapter.content.textDirection == ResourceLanguageTextDirection.rtl,
      ),
      isTrue,
    );
  });

  test('ignores out-of-range scroll references', () async {
    final vm = _createWindow();
    addTearDown(vm.dispose);
    await vm.idle;

    vm.updateScrollState(const Reference(bookId: 1, chapter: 99, verse: 1));

    expect(_chapters(vm), [3, 4, 5, 6, 7]);
    expect(vm.scrollState.chapter, 5);
  });
}
