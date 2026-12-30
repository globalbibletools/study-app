import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/audio_query_service.dart';
import 'package:gbt/domains/bible_core/audio_timing.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/features/audio_player/audio_player_view_model.dart';
import 'package:gbt/services/service_locator.dart';

class _ChapterWatch {
  late final StreamController<AudioChapter> controller =
      StreamController<AudioChapter>(
        onCancel: () {
          cancelCount++;
        },
      );

  int cancelCount = 0;

  Future<void> close() async {
    if (!controller.isClosed) await controller.close();
  }
}

class _FakeAudioQueryService extends Fake implements AudioQueryService {
  int speakerRequests = 0;
  final List<({String source, int bookId, int chapter})> chapterRequests = [];
  final Map<Testament, List<Resource>> speakersByTestament = {};
  final List<AudioChapter> chapterResponses = [];
  final List<_ChapterWatch> chapterWatches = [];
  final List<({String source, int bookId, int chapter})> chapterWatchRequests =
      [];

  @override
  Future<Map<Testament, List<Resource>>> getSpeakers() async {
    speakerRequests++;
    return speakersByTestament;
  }

  @override
  Future<AudioChapter> getChapter(
    String source,
    int bookId,
    int chapter,
  ) async {
    chapterRequests.add((source: source, bookId: bookId, chapter: chapter));
    if (chapterResponses.isEmpty) {
      throw AudioMissingException(source, bookId, chapter);
    }
    return chapterResponses.removeAt(0);
  }

  @override
  Stream<AudioChapter> watchChapter(String source, int bookId, int chapter) {
    chapterWatchRequests.add((
      source: source,
      bookId: bookId,
      chapter: chapter,
    ));
    final watch = _ChapterWatch();
    chapterWatches.add(watch);
    return watch.controller.stream;
  }

  Future<void> close() async {
    for (final watch in chapterWatches) {
      await watch.close();
    }
  }
}

Resource _speaker(String id, String name) {
  return Resource(id: id, type: ResourceType.audio, resourceName: name);
}

AudioChapter _chapter({double start = 0}) {
  return AudioChapter(
    audioUrl: 'file:///chapter.mp3',
    timings: [AudioTiming(verseId: 1001001, start: start, end: start + 1)],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeAudioQueryService audioQueryService;
  AudioPlayerViewModel? viewModel;

  setUp(() async {
    await getIt.reset();
    getIt.registerSingleton<BibleNavigation>(
      BibleNavigation.withCounts({(1, 1): 5}),
    );
    audioQueryService = _FakeAudioQueryService();
    getIt.registerSingleton<AudioQueryService>(audioQueryService);
    viewModel = null;
  });

  tearDown(() async {
    await viewModel?.dispose();
    await audioQueryService.close();
    await getIt.reset();
    viewModel = null;
  });

  Future<AudioPlayerViewModel> createViewModel() async {
    final created = AudioPlayerViewModel();
    viewModel = created;
    await pumpEventQueue();
    return created;
  }

  test('loads speakers on initialization and chapter on open', () async {
    audioQueryService.speakersByTestament[Testament.ot] = [
      _speaker('OT/RDB', 'Reader'),
    ];
    final viewModel = await createViewModel();

    await viewModel.openAt(const Reference(bookId: 1, chapter: 1, verse: 2));

    expect(audioQueryService.speakerRequests, 1);
    expect(audioQueryService.chapterRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
    ]);
    expect(viewModel.error, isA<AudioFileMissingError>());
    expect(viewModel.speakers[Testament.ot]!.map((s) => s.id), ['OT/RDB']);
    expect(
      viewModel.error!.reference,
      const Reference(bookId: 1, chapter: 1, verse: 2),
    );
    expect(audioQueryService.chapterWatchRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
    ]);
    expect(audioQueryService.chapterWatches.single.cancelCount, 0);

    await viewModel.close();
    await pumpEventQueue();

    expect(audioQueryService.chapterWatches.single.cancelCount, 1);
    expect(viewModel.reference.value, isNull);
    expect(viewModel.error, isNull);
  });

  test('reloads chapter when source changes', () async {
    audioQueryService.speakersByTestament[Testament.ot] = [
      _speaker('OT/RDB', 'Reader'),
      _speaker('OT/OTHER', 'Other'),
    ];
    final viewModel = await createViewModel();

    await viewModel.openAt(const Reference(bookId: 1, chapter: 1, verse: 1));
    expect(audioQueryService.chapterRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
    ]);

    await viewModel.changeSource('OTHER');

    expect(audioQueryService.chapterRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
      (source: 'OTHER', bookId: 1, chapter: 1),
    ]);
    expect(viewModel.audioSource.ot, 'OTHER');
    expect(viewModel.speakers[Testament.ot]!.map((s) => s.id), [
      'OT/RDB',
      'OT/OTHER',
    ]);
  });

  test('loads speakers once and reuses them across books', () async {
    audioQueryService.speakersByTestament[Testament.ot] = [
      _speaker('OT/RDB', 'Reader'),
    ];
    audioQueryService.speakersByTestament[Testament.nt] = [
      _speaker('NT/TK', 'Greek'),
    ];
    final viewModel = await createViewModel();

    await viewModel.openAt(const Reference(bookId: 1, chapter: 1, verse: 1));
    await viewModel.jumpTo(const Reference(bookId: 40, chapter: 1, verse: 1));

    expect(audioQueryService.speakerRequests, 1);
    expect(audioQueryService.chapterRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
      (source: 'TK', bookId: 40, chapter: 1),
    ]);
    expect(viewModel.speakers[Testament.nt]!.map((s) => s.id), ['NT/TK']);
    expect(
      viewModel.error?.reference,
      const Reference(bookId: 40, chapter: 1, verse: 1),
    );
  });

  test('reloads chapter when watched chapter data changes', () async {
    audioQueryService.speakersByTestament[Testament.ot] = [
      _speaker('OT/RDB', 'Reader'),
    ];
    final viewModel = await createViewModel();

    await viewModel.openAt(const Reference(bookId: 1, chapter: 1, verse: 1));
    await pumpEventQueue();
    expect(audioQueryService.chapterRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
    ]);

    final watch = audioQueryService.chapterWatches.single;
    watch.controller.add(_chapter(start: 1));
    await pumpEventQueue();
    expect(audioQueryService.chapterRequests, hasLength(1));

    watch.controller.add(_chapter(start: 2));
    await pumpEventQueue();
    expect(audioQueryService.chapterRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
      (source: 'RDB', bookId: 1, chapter: 1),
    ]);
  });

  test('switches chapter watch when jumping to another chapter', () async {
    audioQueryService.speakersByTestament[Testament.ot] = [
      _speaker('OT/RDB', 'Reader'),
    ];
    final viewModel = await createViewModel();

    await viewModel.openAt(const Reference(bookId: 1, chapter: 1, verse: 1));
    await viewModel.jumpTo(const Reference(bookId: 1, chapter: 2, verse: 1));
    await pumpEventQueue();

    expect(audioQueryService.chapterWatchRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
      (source: 'RDB', bookId: 1, chapter: 2),
    ]);
    expect(audioQueryService.chapterWatches.first.cancelCount, 1);
  });

  test('source setting updates only the matching testament', () {
    const setting = SourceSetting(ot: 'RDB', nt: 'TK');
    expect(setting.forTestament(Testament.ot), 'RDB');
    expect(setting.withTestament(Testament.nt, 'SRGNT').nt, 'SRGNT');
    expect(setting.withTestament(Testament.ot, 'OTHER').ot, 'OTHER');
  });
}
