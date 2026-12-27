import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/bible_window_view_model.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/resources/resource_service.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart';

class _FakeBibleService implements BibleService {
  final requested = <String>[];
  final gates = <(String, int, int), List<Completer<List<UsfmLine>>>>{};
  final missingBibles = <String>{};
  final failingChapters = <(String, int, int)>{};

  @override
  ResourceLanguageTextDirection get currentTextDirection =>
      ResourceLanguageTextDirection.ltr;

  @override
  void addBibleResourceChangeListener(BibleResourceChangeListener listener) {}

  @override
  void removeBibleResourceChangeListener(
    BibleResourceChangeListener listener,
  ) {}

  @override
  Future<bool> bibleExists(String bibleId) async =>
      !missingBibles.contains(bibleId);

  @override
  Future<List<UsfmLine>> getChapter(
    int bookId,
    int chapter, {
    required String bibleId,
    bool acquire = true,
  }) async {
    final key = (bibleId, bookId, chapter);
    requested.add('$bibleId:$bookId:$chapter');
    final pending = gates[key];
    if (pending != null && pending.isNotEmpty) {
      return pending.removeAt(0).future;
    }
    if (missingBibles.contains(bibleId) || failingChapters.contains(key)) {
      throw ResourceAcquisitionFailedException(ResourceType.bible, bibleId);
    }
    return [_line('$bibleId $bookId:$chapter')];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

UsfmLine _line(String text) =>
    UsfmLine(bookChapterVerse: 1001001, text: text, format: ParagraphFormat.p);

BibleNavigation _navigation() => BibleNavigation.withCounts({
  for (var chapter = 1; chapter <= 20; chapter++) (1, chapter): 3,
});

BibleWindowViewModel _createWindow(
  _FakeBibleService service,
  ValueNotifier<String> currentBible, {
  int windowRadius = 2,
  String initialBible = 'first',
}) {
  currentBible.value = initialBible;
  return BibleWindowViewModel(
    bibleService: service,
    currentBible: currentBible,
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
  late _FakeBibleService service;
  late ValueNotifier<String> currentBible;

  setUp(() {
    service = _FakeBibleService();
    currentBible = ValueNotifier('first');
    getIt.registerSingleton<BibleNavigation>(_navigation());
  });

  tearDown(() async {
    currentBible.dispose();
    await getIt.reset();
  });

  test('loads a contiguous initial window', () async {
    final vm = _createWindow(service, currentBible);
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
  });

  test('window slides as the scroll state advances', () async {
    final vm = _createWindow(service, currentBible);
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
    final vm = _createWindow(service, currentBible);
    addTearDown(vm.dispose);
    await vm.idle;

    expect(_chapter(vm, 3), isNotNull);

    vm.updateScrollState(const Reference(bookId: 1, chapter: 6, verse: 1));
    await vm.idle;

    expect(_chapter(vm, 3), isNull);
    expect(_chapters(vm), [4, 5, 6, 7, 8]);
  });

  test('prefetches ahead of the scroll direction', () async {
    final vm = _createWindow(service, currentBible);
    addTearDown(vm.dispose);
    await vm.idle;

    expect(_chapter(vm, 7), isNotNull);

    vm.updateScrollState(const Reference(bookId: 1, chapter: 6, verse: 1));
    await vm.idle;

    expect(service.requested, contains('first:1:8'));
    expect(_chapter(vm, 8), isNotNull);

    vm.updateScrollState(const Reference(bookId: 1, chapter: 4, verse: 1));
    await vm.idle;

    expect(service.requested, contains('first:1:2'));
    expect(_chapter(vm, 2), isNotNull);
  });

  test('bible switch reloads the window for the new bible', () async {
    final vm = _createWindow(service, currentBible);
    addTearDown(vm.dispose);
    await vm.idle;

    expect(_chapter(vm, 5)!.content.lines.first.text, 'first 1:5');

    currentBible.value = 'second';

    expect(vm.sourceId, 'second');
    expect(vm.chapters, isEmpty);
    expect(vm.seedState.isLoading, isTrue);
    expect(vm.seedState.targetKey, _key(5, bibleId: 'second'));
    expect(vm.leadingState.isIdle, isTrue);
    expect(vm.trailingState.isIdle, isTrue);

    await vm.idle;

    expect(_chapters(vm), [3, 4, 5, 6, 7]);
    expect(
      vm.chapters.every((chapter) => chapter.key.sourceId == 'second'),
      isTrue,
    );
    expect(
      _chapter(vm, 5, bibleId: 'second')!.content.lines.first.text,
      'second 1:5',
    );
    expect(
      service.requested.where((entry) => entry.startsWith('second:')),
      hasLength(5),
    );
  });

  test(
    'stale loads from an abandoned window do not overwrite fresh state',
    () async {
      final gate = Completer<List<UsfmLine>>();
      service.gates[('first', 1, 5)] = [gate];
      final vm = _createWindow(service, currentBible);
      addTearDown(vm.dispose);
      await pumpEventQueue();

      vm.updateScrollState(const Reference(bookId: 1, chapter: 9, verse: 1));
      vm.updateScrollState(const Reference(bookId: 1, chapter: 5, verse: 1));

      gate.complete([_line('stale')]);
      await vm.idle;

      final loaded = _chapter(vm, 5)!;
      expect(loaded.content.lines.first.text, 'first 1:5');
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
      service.missingBibles.add('missing');
      final vm = _createWindow(service, currentBible, initialBible: 'missing');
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
    final vm = _createWindow(service, currentBible);
    addTearDown(vm.dispose);
    await vm.idle;

    service.failingChapters.add(('first', 1, 8));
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
      final vm = _createWindow(service, currentBible);
      addTearDown(vm.dispose);
      await vm.idle;

      service.failingChapters.add(('first', 1, 8));
      vm.updateScrollState(const Reference(bookId: 1, chapter: 6, verse: 1));
      await vm.idle;

      expect(vm.trailingState.hasError, isTrue);
      expect(vm.trailingState.targetKey, _key(8));
      final requestsAfterFailure = service.requested.length;

      vm.updateScrollState(const Reference(bookId: 1, chapter: 7, verse: 1));
      await vm.idle;

      expect(vm.trailingState.hasError, isTrue);
      expect(vm.trailingState.targetKey, _key(8));
      expect(service.requested.length, requestsAfterFailure);

      service.failingChapters.remove(('first', 1, 8));
      vm.retry();
      await vm.idle;

      expect(vm.trailingState.isIdle, isTrue);
      expect(_chapter(vm, 8), isNotNull);
    },
  );

  test('reload refreshes loaded chapters in place', () async {
    final vm = _createWindow(service, currentBible);
    addTearDown(vm.dispose);
    await vm.idle;

    final loaded = List.of(vm.chapters);
    var notifications = 0;
    vm.addListener(() => notifications++);

    vm.reload();
    expect(vm.chapters, isNotEmpty);
    await vm.idle;

    expect(vm.chapters.map((chapter) => chapter.key), [
      for (final chapter in loaded) chapter.key,
    ]);
    expect(_chapter(vm, 5)!.content.lines.first.text, 'first 1:5');
    expect(notifications, greaterThan(0));
  });

  test('ignores out-of-range scroll references', () async {
    final vm = _createWindow(service, currentBible);
    addTearDown(vm.dispose);
    await vm.idle;

    vm.updateScrollState(const Reference(bookId: 1, chapter: 99, verse: 1));

    expect(_chapters(vm), [3, 4, 5, 6, 7]);
    expect(vm.scrollState.chapter, 5);
  });
}
