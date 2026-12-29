import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/audio/audio_repository.dart';
import 'package:gbt/domains/resources/download_service.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:path/path.dart' as p;

class _FakeResourceService extends Fake implements ResourceService {
  final Map<String, String> localPaths = {};
  final List<String> localPathRequests = [];

  @override
  Future<String> getResourceLocalPath(
    ResourceType resourceType,
    String id,
  ) async {
    localPathRequests.add(id);
    final path = localPaths[id];
    if (path == null) {
      throw ResourceMissingException(resourceType, id);
    }
    return path;
  }

  @override
  Future<String> getResourceStreamingUrl(
    ResourceType resourceType,
    String id,
  ) async {
    return 'https://example.com/audio/v1/$id';
  }
}

class _FakeDownloadService extends Fake implements DownloadService {
  final Set<String> existing = {};
  final Map<String, Uint8List> bytes = {};
  final Map<String, List<Uint8List>> byteResponses = {};
  final Map<String, List<Completer<void>>> gates = {};
  final List<String> checkCalls = [];
  final List<String> getBytesCalls = [];

  void addGate(String url, Completer<void> gate) {
    (gates[url] ??= []).add(gate);
  }

  @override
  Future<bool> checkExistence(String url) async {
    checkCalls.add(url);
    return existing.contains(url);
  }

  @override
  Future<Uint8List> getBytes(String url) async {
    getBytesCalls.add(url);
    final responseQueue = byteResponses[url];
    final data = responseQueue != null && responseQueue.isNotEmpty
        ? responseQueue.removeAt(0)
        : bytes[url];
    final urlGates = gates[url];
    if (urlGates != null && urlGates.isNotEmpty) {
      await urlGates.removeAt(0).future;
    }
    if (data == null) throw HttpNotFoundException(url);
    return data;
  }
}

Resource _audioResource({
  required String id,
  String resourceName = 'Audio',
  bool installable = true,
  ServerState serverState = ServerState.available,
  InstallState installState = InstallState.notInstalled,
  String serverUpdatedAt = 'v1',
  String? localUpdatedAt,
}) {
  return Resource(
    id: id,
    type: ResourceType.audio,
    resourceName: resourceName,
    installableDetails: installable
        ? InstallableDetails(
            serverState: serverState,
            serverUpdatedAt: serverUpdatedAt,
            sha256: 'sha-$id',
            size: 100,
            url: 'https://example.com/audio/$id.zip',
            installState: installState,
            localUpdatedAt: localUpdatedAt,
          )
        : null,
  );
}

Resource _glossResource(String id) {
  return Resource(
    id: id,
    type: ResourceType.gloss,
    resourceName: 'Gloss $id',
    installableDetails: const InstallableDetails(
      serverState: ServerState.available,
      serverUpdatedAt: 'v1',
      sha256: 'sha',
      size: 100,
      url: 'https://example.com/gloss.zip',
      installState: InstallState.notInstalled,
    ),
  );
}

Future<void> _replaceResources(
  ResourceRepository repository,
  ResourceType type,
  List<Resource> resources,
) {
  return repository.unitOfWork(
    (uow) => uow.replaceResourcesFromManifest(type, resources),
  );
}

Future<void> _setInstallState(
  ResourceRepository repository,
  String id,
  InstallState state,
) {
  return repository.unitOfWork(
    (uow) => uow.setInstallState(ResourceType.audio, id, state),
  );
}

Future<void> _waitFor(bool Function() condition) async {
  for (var i = 0; i < 400; i++) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  fail('Condition was not met in time');
}

class _Record {
  const _Record({
    required this.book,
    required this.chapter,
    required this.verse,
    required this.start,
    required this.end,
  });

  final int book;
  final int chapter;
  final int verse;
  final int start;
  final int end;
}

Uint8List _records(List<_Record> records) {
  final data = ByteData(records.length * 11);
  for (var i = 0; i < records.length; i++) {
    final record = records[i];
    final offset = i * 11;
    data.setUint8(offset, record.book);
    data.setUint8(offset + 1, record.chapter);
    data.setUint8(offset + 2, record.verse);
    data.setUint32(offset + 3, record.start);
    data.setUint32(offset + 7, record.end);
  }
  return data.buffer.asUint8List();
}

String _localDirectory(Directory temp, String resourceId) {
  return p.join(temp.path, resourceId.replaceAll('/', '_'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ResourceRepository resources;
  late _FakeResourceService resourceService;
  late _FakeDownloadService downloadService;
  late AudioRepository repository;
  late Directory temp;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await getIt.reset();
    temp = await Directory.systemTemp.createTemp('audio_repository_');
    resources = ResourceRepository.inMemory();
    resourceService = _FakeResourceService();
    downloadService = _FakeDownloadService();
    getIt.registerSingleton<ResourceRepository>(resources);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<DownloadService>(downloadService);
    repository = AudioRepository();
  });

  tearDown(() async {
    await temp.delete(recursive: true);
    await getIt.reset();
  });

  Future<void> writeLocal(
    String resourceId, {
    bool audio = true,
    bool timings = true,
    Uint8List? timingBytes,
  }) async {
    final dir = Directory(_localDirectory(temp, resourceId));
    await dir.create(recursive: true);
    if (audio) {
      await File(p.join(dir.path, '001.mp3')).writeAsBytes([]);
    }
    if (timings) {
      await File(
        p.join(dir.path, 'timings.bin'),
      ).writeAsBytes(timingBytes ?? Uint8List(0));
    }
    resourceService.localPaths[resourceId] = dir.path;
  }

  Future<void> removeLocal(String resourceId) async {
    resourceService.localPaths.remove(resourceId);
    final dir = Directory(_localDirectory(temp, resourceId));
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  String audioUrl(String resourceId, int chapter) =>
      'https://example.com/audio/v1/$resourceId/${chapter.toString().padLeft(3, '0')}.mp3';

  String timingsUrl(String resourceId) =>
      'https://example.com/audio/v1/$resourceId/timings.bin';

  test('timing model exposes verse number from verse id', () {
    expect(AudioTiming(verseId: 1001007, start: 1.0, end: 2.0).verseNumber, 7);
  });

  group('getChapter', () {
    test('returns local audio and parsed chapter timings', () async {
      final id = 'OT/RDB/Gen';
      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(id: id, installState: InstallState.installed),
      ]);
      await writeLocal(
        id,
        timingBytes: _records([
          const _Record(book: 1, chapter: 1, verse: 1, start: 0, end: 150),
          const _Record(book: 1, chapter: 1, verse: 2, start: 150, end: 42),
          const _Record(
            book: 1,
            chapter: 2,
            verse: 1,
            start: 0,
            end: 0xFFFFFFFF,
          ),
        ]),
      );
      await File(p.join(_localDirectory(temp, id), '002.mp3')).writeAsBytes([]);

      final state = await repository.getChapter('RDB', 1, 1);
      expect(state, isA<AudioChapterAvailable>());
      final available = state as AudioChapterAvailable;
      expect(
        available.audioUrl,
        Uri.file(p.join(_localDirectory(temp, id), '001.mp3')).toString(),
      );
      expect(available.timings, hasLength(2));
      expect(available.timings[0].verseNumber, 1);
      expect(available.timings[0].start, 0);
      expect(available.timings[0].end, closeTo(1.5, 0.001));
      expect(available.timings[1].verseNumber, 2);
      expect(available.timings[1].start, closeTo(1.5, 0.001));
      expect(available.timings[1].end, closeTo(0.42, 0.001));

      final secondChapter = await repository.getChapter('RDB', 1, 2);
      expect(secondChapter, isA<AudioChapterAvailable>());
      expect(
        (secondChapter as AudioChapterAvailable).timings.single.end,
        double.infinity,
      );

      expect(
        await repository.getChapter('RDB', 1, 3),
        isA<AudioChapterUnavailable>(),
      );
    });

    test(
      'falls back to streaming when install state is not installed',
      () async {
        final id = 'OT/RDB/Gen';
        await _replaceResources(resources, ResourceType.audio, [
          _audioResource(id: id),
        ]);
        downloadService.existing.add(audioUrl(id, 1));
        downloadService.bytes[timingsUrl(id)] = _records([
          const _Record(book: 1, chapter: 1, verse: 1, start: 100, end: 200),
        ]);

        final state = await repository.getChapter('RDB', 1, 1);
        expect(state, isA<AudioChapterAvailable>());
        final available = state as AudioChapterAvailable;
        expect(available.audioUrl, audioUrl(id, 1));
        expect(available.timings.single.start, closeTo(1, 0.001));
      },
    );

    test(
      'falls back to streaming audio and timings when local audio is missing',
      () async {
        final id = 'OT/RDB/Gen';
        await _replaceResources(resources, ResourceType.audio, [
          _audioResource(id: id, installState: InstallState.installed),
        ]);
        await writeLocal(
          id,
          audio: false,
          timingBytes: _records([
            const _Record(book: 1, chapter: 1, verse: 1, start: 300, end: 400),
          ]),
        );
        downloadService.existing.add(audioUrl(id, 1));
        downloadService.bytes[timingsUrl(id)] = _records([
          const _Record(book: 1, chapter: 1, verse: 1, start: 500, end: 600),
        ]);

        final state = await repository.getChapter('RDB', 1, 1);
        expect(state, isA<AudioChapterAvailable>());
        final available = state as AudioChapterAvailable;
        expect(available.audioUrl, audioUrl(id, 1));
        expect(available.timings.single.start, closeTo(5, 0.001));
      },
    );

    test(
      'falls back to streaming audio and timings when local timings are missing',
      () async {
        final id = 'OT/RDB/Gen';
        await _replaceResources(resources, ResourceType.audio, [
          _audioResource(id: id, installState: InstallState.installed),
        ]);
        await writeLocal(id, timings: false);
        downloadService.existing.add(audioUrl(id, 1));
        downloadService.bytes[timingsUrl(id)] = _records([
          const _Record(book: 1, chapter: 1, verse: 1, start: 700, end: 800),
        ]);

        final state = await repository.getChapter('RDB', 1, 1);
        expect(state, isA<AudioChapterAvailable>());
        final available = state as AudioChapterAvailable;
        expect(available.audioUrl, audioUrl(id, 1));
        expect(available.timings.single.start, closeTo(7, 0.001));
      },
    );

    test(
      'returns unavailable when neither local nor streaming works',
      () async {
        final id = 'OT/RDB/Gen';
        await _replaceResources(resources, ResourceType.audio, [
          _audioResource(id: id),
        ]);

        expect(
          await repository.getChapter('RDB', 1, 1),
          isA<AudioChapterUnavailable>(),
        );

        downloadService.existing.add(audioUrl(id, 1));
        expect(
          await repository.getChapter('RDB', 1, 1),
          isA<AudioChapterUnavailable>(),
        );
      },
    );

    test('returns unavailable for an invalid book id', () async {
      expect(
        await repository.getChapter('RDB', 0, 1),
        isA<AudioChapterUnavailable>(),
      );
      expect(
        await repository.getChapter('RDB', 67, 1),
        isA<AudioChapterUnavailable>(),
      );
    });

    test('keeps removed-but-installed resources playable', () async {
      final id = 'OT/RDB/Gen';
      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(
          id: id,
          serverState: ServerState.removed,
          installState: InstallState.installed,
        ),
      ]);
      await writeLocal(
        id,
        timingBytes: _records([
          const _Record(book: 1, chapter: 1, verse: 1, start: 200, end: 300),
        ]),
      );

      final state = await repository.getChapter('RDB', 1, 1);
      expect(state, isA<AudioChapterAvailable>());
      expect(
        (state as AudioChapterAvailable).timings.single.start,
        closeTo(2, 0.001),
      );
    });

    test('does not reuse cached timings after replacement', () async {
      final id = 'OT/RDB/Gen';
      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(
          id: id,
          installState: InstallState.installed,
          serverUpdatedAt: 'v1',
        ),
      ]);
      await writeLocal(
        id,
        timingBytes: _records([
          const _Record(book: 1, chapter: 1, verse: 1, start: 100, end: 200),
        ]),
      );

      final first = await repository.getChapter('RDB', 1, 1);
      expect((first as AudioChapterAvailable).timings.single.start, 1);

      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(
          id: id,
          installState: InstallState.installed,
          serverUpdatedAt: 'v2',
        ),
      ]);
      await writeLocal(
        id,
        timingBytes: _records([
          const _Record(book: 1, chapter: 1, verse: 1, start: 900, end: 100),
        ]),
      );

      final second = await repository.getChapter('RDB', 1, 1);
      expect((second as AudioChapterAvailable).timings.single.start, 9);
    });

    test('does not reuse cached local timings after delete', () async {
      final id = 'OT/RDB/Gen';
      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(id: id, installState: InstallState.installed),
      ]);
      await writeLocal(
        id,
        timingBytes: _records([
          const _Record(book: 1, chapter: 1, verse: 1, start: 100, end: 200),
        ]),
      );

      final local = await repository.getChapter('RDB', 1, 1);
      expect((local as AudioChapterAvailable).timings.single.start, 1);

      await removeLocal(id);
      await _setInstallState(resources, id, InstallState.notInstalled);
      downloadService.existing.add(audioUrl(id, 1));
      downloadService.bytes[timingsUrl(id)] = _records([
        const _Record(book: 1, chapter: 1, verse: 1, start: 500, end: 600),
      ]);

      final streamed = await repository.getChapter('RDB', 1, 1);
      expect(streamed, isA<AudioChapterAvailable>());
      expect(
        (streamed as AudioChapterAvailable).timings.single.start,
        closeTo(5, 0.001),
      );
      expect(streamed.audioUrl, audioUrl(id, 1));
    });

    test('does not reuse cached streaming timings after download', () async {
      final id = 'OT/RDB/Gen';
      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(id: id),
      ]);
      downloadService.existing.add(audioUrl(id, 1));
      downloadService.bytes[timingsUrl(id)] = _records([
        const _Record(book: 1, chapter: 1, verse: 1, start: 100, end: 200),
      ]);

      final streamed = await repository.getChapter('RDB', 1, 1);
      expect((streamed as AudioChapterAvailable).timings.single.start, 1);

      await writeLocal(
        id,
        timingBytes: _records([
          const _Record(book: 1, chapter: 1, verse: 1, start: 800, end: 900),
        ]),
      );
      await _setInstallState(resources, id, InstallState.installed);

      final local = await repository.getChapter('RDB', 1, 1);
      expect(local, isA<AudioChapterAvailable>());
      final available = local as AudioChapterAvailable;
      expect(available.timings.single.start, closeTo(8, 0.001));
      expect(
        available.audioUrl,
        Uri.file(p.join(_localDirectory(temp, id), '001.mp3')).toString(),
      );
    });
  });

  group('watchSpeakers', () {
    test('watches testament speakers', () async {
      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(
          id: 'OT/RDB',
          resourceName: 'Reader',
          installable: false,
        ),
        _audioResource(
          id: 'OT/OTHER',
          resourceName: 'Other',
          installable: false,
        ),
        _audioResource(id: 'NT/TK', resourceName: 'Greek', installable: false),
      ]);

      final emissions = <AudioSpeakersState>[];
      final subscription = repository.watchSpeakers(1).listen(emissions.add);
      addTearDown(subscription.cancel);

      await _waitFor(() => emissions.isNotEmpty);
      expect(emissions.last.speakers.map((s) => s.id).toSet(), {
        'OT/RDB',
        'OT/OTHER',
      });

      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(
          id: 'OT/RDB',
          resourceName: 'Reader',
          installable: false,
        ),
        _audioResource(id: 'OT/NEW', resourceName: 'New', installable: false),
        _audioResource(id: 'NT/TK', resourceName: 'Greek', installable: false),
      ]);
      await _waitFor(
        () =>
            emissions.length == 2 &&
            emissions.last.speakers.map((s) => s.id).toSet().containsAll([
              'OT/RDB',
              'OT/NEW',
            ]),
      );
    });

    test('emits an empty state for invalid book ids', () async {
      final state = await repository.watchSpeakers(67).first;
      expect(state.speakers, isEmpty);
    });

    test('re-emits the current state to a new subscriber', () async {
      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(
          id: 'OT/RDB',
          resourceName: 'Reader',
          installable: false,
        ),
      ]);

      final stream = repository.watchSpeakers(1);
      final first = <AudioSpeakersState>[];
      final firstSubscription = stream.listen(first.add);
      await _waitFor(() => first.isNotEmpty);
      await firstSubscription.cancel();

      final second = <AudioSpeakersState>[];
      final secondSubscription = stream.listen(second.add);
      addTearDown(secondSubscription.cancel);
      await _waitFor(() => second.isNotEmpty);

      expect(second.first, first.first);
      expect(second.first.speakers.single.id, 'OT/RDB');
    });
  });

  group('watchChapter', () {
    test('re-emits the current state to a new subscriber', () async {
      final id = 'OT/RDB/Gen';
      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(id: id, installState: InstallState.installed),
      ]);
      await writeLocal(
        id,
        timingBytes: _records([
          const _Record(book: 1, chapter: 1, verse: 1, start: 100, end: 200),
        ]),
      );

      final stream = repository.watchChapter('RDB', 1, 1);
      final first = <AudioChapterState>[];
      final firstSubscription = stream.listen(first.add);
      await _waitFor(() => first.isNotEmpty);
      await firstSubscription.cancel();

      final second = <AudioChapterState>[];
      final secondSubscription = stream.listen(second.add);
      addTearDown(secondSubscription.cancel);
      await _waitFor(() => second.isNotEmpty);

      expect(second.first, first.first);
      expect(second.first, isA<AudioChapterAvailable>());
    });

    test(
      'emits current state, stays open across unavailable and recovery',
      () async {
        final id = 'OT/RDB/Gen';
        await _replaceResources(resources, ResourceType.audio, [
          _audioResource(id: id, installState: InstallState.installed),
        ]);
        await writeLocal(
          id,
          timingBytes: _records([
            const _Record(book: 1, chapter: 1, verse: 1, start: 100, end: 200),
          ]),
        );

        final emissions = <AudioChapterState>[];
        final subscription = repository
            .watchChapter('RDB', 1, 1)
            .listen(emissions.add);
        addTearDown(subscription.cancel);

        await _waitFor(
          () =>
              emissions.length == 1 && emissions.first is AudioChapterAvailable,
        );
        expect(
          (emissions.first as AudioChapterAvailable).timings.single.start,
          1,
        );

        await removeLocal(id);
        await _setInstallState(resources, id, InstallState.notInstalled);
        await _waitFor(
          () =>
              emissions.length == 2 &&
              emissions.last is AudioChapterUnavailable,
        );

        await writeLocal(
          id,
          timingBytes: _records([
            const _Record(book: 1, chapter: 1, verse: 1, start: 400, end: 500),
          ]),
        );
        await _setInstallState(resources, id, InstallState.installed);
        await _waitFor(
          () =>
              emissions.length == 3 && emissions.last is AudioChapterAvailable,
        );
        expect(
          (emissions.last as AudioChapterAvailable).timings.single.start,
          closeTo(4, 0.001),
        );
      },
    );

    test('dedupes unrelated row invalidations', () async {
      final id = 'OT/RDB/Gen';
      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(id: id, installState: InstallState.installed),
      ]);
      await writeLocal(
        id,
        timingBytes: _records([
          const _Record(book: 1, chapter: 1, verse: 1, start: 100, end: 200),
        ]),
      );

      final emissions = <AudioChapterState>[];
      final subscription = repository
          .watchChapter('RDB', 1, 1)
          .listen(emissions.add);
      addTearDown(subscription.cancel);

      await _waitFor(() => emissions.length == 1);
      final localRequests = resourceService.localPathRequests.length;

      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(id: id, installState: InstallState.installed),
        _audioResource(id: 'OT/RDB/Exo', resourceName: 'Exodus'),
      ]);
      await _replaceResources(resources, ResourceType.gloss, [
        _glossResource('spa'),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(resourceService.localPathRequests.length, localRequests);
      expect(emissions, hasLength(1));
    });

    test('uses latest-wins when row changes while a load is pending', () async {
      final id = 'OT/RDB/Gen';
      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(id: id, serverUpdatedAt: 'v1'),
      ]);
      downloadService.existing.add(audioUrl(id, 1));
      final timings = timingsUrl(id);
      downloadService.byteResponses[timings] = [
        _records([
          const _Record(book: 1, chapter: 1, verse: 1, start: 100, end: 200),
        ]),
        _records([
          const _Record(book: 1, chapter: 1, verse: 1, start: 200, end: 300),
        ]),
      ];
      final firstGate = Completer<void>();
      final secondGate = Completer<void>();
      downloadService.addGate(timings, firstGate);
      downloadService.addGate(timings, secondGate);

      final emissions = <AudioChapterState>[];
      final subscription = repository
          .watchChapter('RDB', 1, 1)
          .listen(emissions.add);
      addTearDown(subscription.cancel);

      await _waitFor(() => downloadService.getBytesCalls.length == 1);

      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(id: id, serverUpdatedAt: 'v2'),
      ]);
      await _waitFor(() => downloadService.getBytesCalls.length == 2);

      secondGate.complete();
      await _waitFor(
        () => emissions.length == 1 && emissions.first is AudioChapterAvailable,
      );
      expect(
        (emissions.first as AudioChapterAvailable).timings.single.start,
        closeTo(2, 0.001),
      );

      firstGate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emissions, hasLength(1));
    });

    test('cancels and ignores stale work on unsubscribe', () async {
      final id = 'OT/RDB/Gen';
      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(id: id, serverUpdatedAt: 'v1'),
      ]);
      downloadService.existing.add(audioUrl(id, 1));
      final timings = timingsUrl(id);
      downloadService.bytes[timings] = _records([
        const _Record(book: 1, chapter: 1, verse: 1, start: 100, end: 200),
      ]);
      final gate = Completer<void>();
      downloadService.addGate(timings, gate);

      final emissions = <AudioChapterState>[];
      final subscription = repository
          .watchChapter('RDB', 1, 1)
          .listen(emissions.add);
      await _waitFor(() => downloadService.getBytesCalls.length == 1);

      await subscription.cancel();
      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emissions, isEmpty);

      await _replaceResources(resources, ResourceType.audio, [
        _audioResource(id: id, serverUpdatedAt: 'v2'),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(downloadService.getBytesCalls, hasLength(1));
    });
  });
}
