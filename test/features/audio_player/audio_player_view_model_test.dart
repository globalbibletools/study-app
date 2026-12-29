import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/audio/audio_repository.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/domains/original_text/bible_navigation.dart';
import 'package:gbt/features/audio_player/audio_player_view_model.dart';
import 'package:gbt/services/service_locator.dart';

class _ChapterWatch {
  _ChapterWatch({
    required this.source,
    required this.bookId,
    required this.chapter,
  }) {
    controller = StreamController<AudioChapterState>(
      onCancel: () {
        cancelCount++;
      },
    );
  }

  final String source;
  final int bookId;
  final int chapter;
  late final StreamController<AudioChapterState> controller;
  int cancelCount = 0;
}

class _FakeAudioRepository extends Fake implements AudioRepository {
  final List<int> speakerBookRequests = [];
  final List<_ChapterWatch> chapterWatches = [];
  final List<StreamController<AudioSpeakersState>> speakerControllers = [];
  final List<({String source, int bookId, int chapter})> chapterRequests = [];
  int speakerCancelCount = 0;

  int get speakerWatchCount => speakerBookRequests.length;

  void emitSpeakers(AudioSpeakersState state) {
    speakerControllers.last.add(state);
  }

  void emitChapter(AudioChapterState state) {
    chapterWatches.last.controller.add(state);
  }

  @override
  Stream<AudioSpeakersState> watchSpeakers(int bookId) {
    speakerBookRequests.add(bookId);
    final controller = StreamController<AudioSpeakersState>(
      onCancel: () {
        speakerCancelCount++;
      },
    );
    speakerControllers.add(controller);
    return controller.stream;
  }

  @override
  Stream<AudioChapterState> watchChapter(
    String source,
    int bookId,
    int chapter,
  ) {
    chapterRequests.add((source: source, bookId: bookId, chapter: chapter));
    final watch = _ChapterWatch(
      source: source,
      bookId: bookId,
      chapter: chapter,
    );
    chapterWatches.add(watch);
    return watch.controller.stream;
  }

  Future<void> close() async {
    for (final controller in speakerControllers) {
      if (!controller.isClosed) await controller.close();
    }
    for (final watch in chapterWatches) {
      if (!watch.controller.isClosed) await watch.controller.close();
    }
  }
}

Resource _speaker(String id, String name) {
  return Resource(id: id, type: ResourceType.audio, resourceName: name);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeAudioRepository audioRepository;
  late AudioPlayerViewModel viewModel;

  setUp(() async {
    await getIt.reset();
    getIt.registerSingleton<BibleNavigation>(
      BibleNavigation.withCounts({(1, 1): 5}),
    );
    audioRepository = _FakeAudioRepository();
    getIt.registerSingleton<AudioRepository>(audioRepository);
    viewModel = AudioPlayerViewModel();
  });

  tearDown(() async {
    await viewModel.dispose();
    await audioRepository.close();
    await getIt.reset();
  });

  test(
    'subscribes to speaker and chapter watches and cancels on close',
    () async {
      final opening = viewModel.openAt(
        const Reference(bookId: 1, chapter: 1, verse: 2),
      );
      await pumpEventQueue();

      expect(audioRepository.speakerBookRequests, [1]);

      audioRepository.emitSpeakers(
        AudioSpeakersState(
          speakers: [_speaker('OT/RDB', 'Reader')],
          available: true,
        ),
      );
      await pumpEventQueue();

      expect(audioRepository.chapterRequests, [
        (source: 'RDB', bookId: 1, chapter: 1),
      ]);

      audioRepository.emitChapter(const AudioChapterUnavailable());
      await opening;

      expect(viewModel.error, isA<AudioFileMissingError>());
      expect(viewModel.speakers.map((s) => s.id), ['OT/RDB']);
      expect(
        viewModel.error!.reference,
        const Reference(bookId: 1, chapter: 1, verse: 2),
      );
      expect(audioRepository.chapterWatches.single.cancelCount, 0);

      await viewModel.close();
      await pumpEventQueue();

      expect(audioRepository.speakerCancelCount, 1);
      expect(audioRepository.chapterWatches.single.cancelCount, 1);
      expect(viewModel.reference.value, isNull);
    },
  );

  test(
    'reloads chapter watch when speakers change the active source',
    () async {
      final opening = viewModel.openAt(
        const Reference(bookId: 1, chapter: 1, verse: 1),
      );
      await pumpEventQueue();
      audioRepository.emitSpeakers(
        AudioSpeakersState(
          speakers: [
            _speaker('OT/RDB', 'Reader'),
            _speaker('OT/OTHER', 'Other'),
          ],
          available: true,
        ),
      );
      await pumpEventQueue();
      audioRepository.emitChapter(const AudioChapterUnavailable());
      await opening;

      expect(audioRepository.chapterRequests, [
        (source: 'RDB', bookId: 1, chapter: 1),
      ]);

      audioRepository.emitSpeakers(
        AudioSpeakersState(
          speakers: [_speaker('OT/OTHER', 'Other')],
          available: true,
        ),
      );
      await pumpEventQueue();

      expect(audioRepository.chapterRequests, [
        (source: 'RDB', bookId: 1, chapter: 1),
        (source: 'OTHER', bookId: 1, chapter: 1),
      ]);
      expect(audioRepository.chapterWatches.first.cancelCount, 1);
      expect(viewModel.speakers.map((s) => s.id), ['OT/OTHER']);
    },
  );

  test('source setting updates only the matching testament', () {
    const setting = SourceSetting(ot: 'RDB', nt: 'TK');
    expect(setting.forTestament(Testament.ot), 'RDB');
    expect(setting.withTestament(Testament.nt, 'SRGNT').nt, 'SRGNT');
    expect(setting.withTestament(Testament.ot, 'OTHER').ot, 'OTHER');
  });
}
