import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/asyncutils/cancellation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/audio_query_service.dart';
import 'package:gbt/domains/bible_core/audio_timing.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/features/audio_player/audio_player_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:just_audio/just_audio.dart';

class _ChapterWatch {
  _ChapterWatch() {
    controller = StreamController<AudioChapter?>(
      onCancel: () {
        _cancelCount++;
      },
    );
  }

  late final StreamController<AudioChapter?> controller;
  int _cancelCount = 0;
  int get cancelCount => _cancelCount;

  Future<void> close() async {
    if (!controller.isClosed) await controller.close();
  }
}

class _FakeAudioQueryService extends Fake implements AudioQueryService {
  int speakerRequests = 0;
  bool emitInitial = true;
  final Map<Testament, List<Resource>> speakersByTestament = {};
  final List<AudioChapter?> chapterResponses = [];
  final List<({String source, int bookId, int chapter})> chapterWatchRequests =
      [];
  final List<_ChapterWatch> chapterWatches = [];

  @override
  Future<Map<Testament, List<Resource>>> getSpeakers() async {
    speakerRequests++;
    return speakersByTestament;
  }

  @override
  Stream<AudioChapter?> watchChapter(String source, int bookId, int chapter) {
    chapterWatchRequests.add((
      source: source,
      bookId: bookId,
      chapter: chapter,
    ));
    final watch = _ChapterWatch();
    chapterWatches.add(watch);
    if (emitInitial) {
      final chapter = chapterResponses.isEmpty
          ? null
          : chapterResponses.removeAt(0);
      watch.controller.add(chapter);
    }
    return watch.controller.stream;
  }

  Future<void> close() async {
    for (final watch in chapterWatches) {
      await watch.close();
    }
  }
}

class _FakeAudioPlayer extends Fake implements AudioPlayer {
  final _durationStream = StreamController<Duration?>.broadcast();
  final _bufferedPositionStream = StreamController<Duration>.broadcast();
  final _positionStream = StreamController<Duration>.broadcast();
  final _playerStateStream = StreamController<PlayerState>.broadcast();
  final _errorStream = StreamController<PlayerException>.broadcast();

  final List<AudioSource> loadedSources = [];
  final List<Duration?> seeks = [];
  double _speed = 1.0;
  bool _playing = false;
  Duration _position = Duration.zero;
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;

  @override
  Stream<Duration?> get durationStream => _durationStream.stream;

  @override
  Stream<Duration> get bufferedPositionStream => _bufferedPositionStream.stream;

  @override
  Stream<Duration> get positionStream => _positionStream.stream;

  @override
  Stream<PlayerState> get playerStateStream => _playerStateStream.stream;

  @override
  Stream<PlayerException> get errorStream => _errorStream.stream;

  @override
  double get speed => _speed;

  @override
  Future<void> setSpeed(double speed) async {
    _speed = speed;
  }

  @override
  bool get playing => _playing;

  @override
  Duration get position => _position;

  @override
  Future<void> play() async {
    playCalls++;
    _playing = true;
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    _playing = false;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _playing = false;
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    seeks.add(position);
    _position = position ?? Duration.zero;
  }

  @override
  Future<Duration?> setAudioSource(
    AudioSource audioSource, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
  }) async {
    loadedSources.add(audioSource);
    return Duration.zero;
  }

  @override
  Future<void> clearAudioSources() async {
    loadedSources.clear();
  }

  @override
  Future<void> dispose() async {}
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
  late _FakeAudioPlayer player;
  AudioPlayerViewModel? viewModel;

  setUp(() async {
    await getIt.reset();
    getIt.registerSingleton<BibleNavigation>(
      BibleNavigation.withCounts({(1, 1): 5}),
    );
    audioQueryService = _FakeAudioQueryService();
    player = _FakeAudioPlayer();
    getIt.registerSingleton<AudioQueryService>(audioQueryService);
    viewModel = null;
  });

  tearDown(() async {
    await viewModel?.disposeAsync();
    await audioQueryService.close();
    await getIt.reset();
    viewModel = null;
  });

  Future<AudioPlayerViewModel> createViewModel() async {
    final created = AudioPlayerViewModel(audioPlayer: player);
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
    expect(audioQueryService.chapterWatchRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
    ]);
    expect(viewModel.error, isA<AudioFileMissingError>());
    expect(viewModel.speakers[Testament.ot]!.map((s) => s.id), ['OT/RDB']);
    expect(
      viewModel.error!.reference,
      const Reference(bookId: 1, chapter: 1, verse: 2),
    );
    expect(viewModel.playbackState, AudioPlaybackState.paused);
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
    expect(audioQueryService.chapterWatchRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
    ]);

    await viewModel.changeSource('OTHER');

    expect(audioQueryService.chapterWatchRequests, [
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
    expect(audioQueryService.chapterWatchRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
      (source: 'TK', bookId: 40, chapter: 1),
    ]);
    expect(viewModel.speakers[Testament.nt]!.map((s) => s.id), ['NT/TK']);
    expect(
      viewModel.error?.reference,
      const Reference(bookId: 40, chapter: 1, verse: 1),
    );
  });

  test(
    'applies watched chapter data without requesting another watch',
    () async {
      audioQueryService.speakersByTestament[Testament.ot] = [
        _speaker('OT/RDB', 'Reader'),
      ];
      final viewModel = await createViewModel();

      await viewModel.openAt(const Reference(bookId: 1, chapter: 1, verse: 1));
      await pumpEventQueue();
      expect(audioQueryService.chapterWatchRequests, [
        (source: 'RDB', bookId: 1, chapter: 1),
      ]);
      expect(viewModel.error, isA<AudioFileMissingError>());

      final watch = audioQueryService.chapterWatches.single;
      watch.controller.add(_chapter(start: 1));
      await pumpEventQueue();
      expect(viewModel.error, isNull);
      expect(player.seeks.last, const Duration(seconds: 1));

      watch.controller.add(_chapter(start: 2));
      await pumpEventQueue();
      expect(audioQueryService.chapterWatchRequests, hasLength(1));
      expect(player.seeks.last, const Duration(seconds: 2));
      expect(player.loadedSources, hasLength(2));
    },
  );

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

  test('stays loading until the chapter result applies', () async {
    audioQueryService.emitInitial = false;
    final viewModel = await createViewModel();

    final open = viewModel.openAt(
      const Reference(bookId: 1, chapter: 1, verse: 1),
    );
    await pumpEventQueue();
    expect(viewModel.playbackState, AudioPlaybackState.loading);
    expect(audioQueryService.chapterWatches, hasLength(1));

    await viewModel.setSpeed(1.5);
    expect(viewModel.speed, 1.5);
    expect(viewModel.playbackState, AudioPlaybackState.loading);

    await viewModel.play();
    await viewModel.pause();
    expect(player.playCalls, 0);
    expect(player.pauseCalls, 0);

    audioQueryService.chapterWatches.single.controller.add(null);
    await open;

    expect(viewModel.playbackState, AudioPlaybackState.paused);
    expect(viewModel.error, isA<AudioFileMissingError>());
  });

  test('supersedes a pending chapter load', () async {
    audioQueryService.emitInitial = false;
    final viewModel = await createViewModel();

    final first = viewModel.openAt(
      const Reference(bookId: 1, chapter: 1, verse: 1),
    );
    await pumpEventQueue();
    final firstError = expectLater(first, throwsA(isA<CancelledError>()));

    final second = viewModel.jumpTo(
      const Reference(bookId: 1, chapter: 2, verse: 1),
    );
    await pumpEventQueue();
    expect(audioQueryService.chapterWatchRequests, [
      (source: 'RDB', bookId: 1, chapter: 1),
      (source: 'RDB', bookId: 1, chapter: 2),
    ]);
    expect(audioQueryService.chapterWatches.first.cancelCount, 1);

    audioQueryService.chapterWatches.last.controller.add(null);
    await second;
    await firstError;

    expect(viewModel.playbackState, AudioPlaybackState.paused);
    expect(
      viewModel.error!.reference,
      const Reference(bookId: 1, chapter: 2, verse: 1),
    );
  });

  test('applies actual errors as unknown errors and recovers', () async {
    audioQueryService.emitInitial = false;
    final viewModel = await createViewModel();

    const reference = Reference(bookId: 1, chapter: 1, verse: 1);
    final open = viewModel.openAt(reference);
    await pumpEventQueue();
    final watch = audioQueryService.chapterWatches.single;

    watch.controller.addError(StateError('boom'));
    await open;
    expect(viewModel.error, isA<AudioUnknownError>());
    expect(viewModel.error!.reference, reference);
    expect(viewModel.playbackState, AudioPlaybackState.paused);

    watch.controller.add(_chapter(start: 1));
    await pumpEventQueue();
    expect(viewModel.error, isNull);
    expect(player.seeks.last, const Duration(seconds: 1));
  });

  test('same-chapter navigation seeks without a chapter request', () async {
    audioQueryService.chapterResponses.add(_chapter(start: 5));
    final viewModel = await createViewModel();

    const reference = Reference(bookId: 1, chapter: 1, verse: 1);
    await viewModel.openAt(reference);
    expect(audioQueryService.chapterWatchRequests, hasLength(1));
    expect(player.seeks.last, const Duration(seconds: 5));

    await viewModel.jumpTo(reference);
    expect(audioQueryService.chapterWatchRequests, hasLength(1));
    expect(player.seeks.last, const Duration(seconds: 5));
  });

  test('source setting updates only the matching testament', () {
    const setting = SourceSetting(ot: 'RDB', nt: 'TK');
    expect(setting.forTestament(Testament.ot), 'RDB');
    expect(setting.withTestament(Testament.nt, 'SRGNT').nt, 'SRGNT');
    expect(setting.withTestament(Testament.ot, 'OTHER').ot, 'OTHER');
  });
}
