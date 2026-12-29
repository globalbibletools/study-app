import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:gbt/domains/resources/download_service.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';

enum Testament {
  ot('OT'),
  nt('NT');

  final String key;
  const Testament(this.key);
}

class AudioTiming {
  final int verseId;
  final double start;
  final double end;

  AudioTiming({required this.verseId, required this.start, required this.end});

  int get verseNumber => verseId % 1000;
}

class AudioSpeakersState {
  const AudioSpeakersState({required this.speakers, required this.available});

  final List<Resource> speakers;
  final bool available;
}

sealed class AudioChapterState {
  const AudioChapterState();
}

class AudioChapterAvailable extends AudioChapterState {
  const AudioChapterAvailable({required this.audioUrl, required this.timings});

  final String audioUrl;
  final List<AudioTiming> timings;
}

class AudioChapterUnavailable extends AudioChapterState {
  const AudioChapterUnavailable();
}

class AudioRepository {
  static const int _newTestamentStartBookId = 40;

  final _resourceRepository = getIt<ResourceRepository>();
  final _resourceService = getIt<ResourceService>();
  final _downloadService = getIt<DownloadService>();

  final Map<(String, _TimingOrigin), _TimingCacheEntry> _timingCache = {};

  static Testament testamentForBookId(int bookId) {
    return bookId < _newTestamentStartBookId ? Testament.ot : Testament.nt;
  }

  String? buildResourceId(String source, int bookId) {
    if (bookId < 1 || bookId > bookKeys.length) return null;
    final bookKey = bookKeys[bookId - 1];
    final testament = testamentForBookId(bookId);
    return '${testament.key}/$source/$bookKey';
  }

  Stream<AudioSpeakersState> watchSpeakers(int bookId) {
    if (bookId < 1 || bookId > bookKeys.length) {
      return Stream.value(
        const AudioSpeakersState(speakers: [], available: false),
      );
    }

    final testament = testamentForBookId(bookId);
    final bookKey = bookKeys[bookId - 1];
    final speakers = _resourceRepository.watchResourcesByPath(
      ResourceType.audio,
      [PathMatcher.exact(testament.key), PathMatcher.any()],
    );
    final bookResources = _resourceRepository
        .watchResourcesByPath(ResourceType.audio, [
          PathMatcher.exact(testament.key),
          PathMatcher.any(),
          PathMatcher.exact(bookKey),
        ]);

    late StreamController<AudioSpeakersState> controller;
    final subscriptions = <StreamSubscription<List<Resource>>>[];
    List<Resource>? latestSpeakers;
    List<Resource>? latestBookResources;
    AudioSpeakersState? lastEmitted;
    var closed = false;

    void emit() {
      final speakersValue = latestSpeakers;
      final bookResourcesValue = latestBookResources;
      if (speakersValue == null || bookResourcesValue == null) return;
      final state = AudioSpeakersState(
        speakers: List.unmodifiable(speakersValue),
        available: bookResourcesValue.any(_isAudioAvailable),
      );
      if (lastEmitted != null && _speakersStatesEqual(lastEmitted!, state)) {
        return;
      }
      lastEmitted = state;
      if (!controller.isClosed) controller.add(state);
    }

    Future<void> cancelSubscriptions() async {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
      subscriptions.clear();
    }

    controller = StreamController<AudioSpeakersState>(
      onListen: () {
        subscriptions.add(
          speakers.listen(
            (value) {
              latestSpeakers = value;
              emit();
            },
            onError: (Object error, StackTrace stackTrace) {
              if (!closed && !controller.isClosed) {
                controller.addError(error, stackTrace);
              }
            },
          ),
        );
        subscriptions.add(
          bookResources.listen(
            (value) {
              latestBookResources = value;
              emit();
            },
            onError: (Object error, StackTrace stackTrace) {
              if (!closed && !controller.isClosed) {
                controller.addError(error, stackTrace);
              }
            },
          ),
        );
      },
      onCancel: () async {
        closed = true;
        await cancelSubscriptions();
      },
    );

    return controller.stream;
  }

  Future<AudioChapterState> getChapter(
    String source,
    int bookId,
    int chapter,
  ) async {
    final resourceId = buildResourceId(source, bookId);
    if (resourceId == null) return const AudioChapterUnavailable();

    try {
      final resource = await _resourceRepository.getResource(
        ResourceType.audio,
        resourceId,
      );
      final revision = _resourceRevision(resource);
      _pruneTimingCache(resourceId, revision);
      return await _loadChapter(
        resourceId: resourceId,
        bookId: bookId,
        chapter: chapter,
        revision: revision,
      );
    } catch (error, stackTrace) {
      log.error(
        'Failed to load audio chapter data for $resourceId',
        error: error,
        stackTrace: stackTrace,
      );
      return const AudioChapterUnavailable();
    }
  }

  Stream<AudioChapterState> watchChapter(
    String source,
    int bookId,
    int chapter,
  ) {
    final resourceId = buildResourceId(source, bookId);
    if (resourceId == null) {
      return Stream.value(const AudioChapterUnavailable());
    }

    late StreamController<AudioChapterState> controller;
    StreamSubscription<Resource?>? rowSubscription;
    var cancelled = false;
    var generation = 0;
    Object? lastRevision;
    var hasRevision = false;

    void load() {
      final loadGeneration = ++generation;
      unawaited(
        getChapter(source, bookId, chapter).then(
          (state) {
            if (cancelled || loadGeneration != generation) return;
            if (!controller.isClosed) controller.add(state);
          },
          onError: (Object error, StackTrace stackTrace) {
            if (cancelled || loadGeneration != generation) return;
            log.error(
              'Failed to watch audio chapter data for $resourceId',
              error: error,
              stackTrace: stackTrace,
            );
            if (!controller.isClosed) {
              controller.add(const AudioChapterUnavailable());
            }
          },
        ),
      );
    }

    controller = StreamController<AudioChapterState>(
      onListen: () {
        rowSubscription = _resourceRepository
            .watchResource(ResourceType.audio, resourceId)
            .listen(
              (resource) {
                if (cancelled) return;
                final revision = _resourceRevision(resource);
                if (hasRevision && revision == lastRevision) return;
                hasRevision = true;
                lastRevision = revision;
                load();
              },
              onError: (Object error, StackTrace stackTrace) {
                if (cancelled) return;
                log.error(
                  'Failed to watch audio resource row for $resourceId',
                  error: error,
                  stackTrace: stackTrace,
                );
                if (!controller.isClosed) {
                  controller.add(const AudioChapterUnavailable());
                }
              },
            );
      },
      onCancel: () async {
        cancelled = true;
        generation++;
        await rowSubscription?.cancel();
        rowSubscription = null;
      },
    );

    return controller.stream;
  }

  Future<AudioChapterState> _loadChapter({
    required String resourceId,
    required int bookId,
    required int chapter,
    required Object revision,
  }) async {
    final fileName = _chapterFileName(chapter);

    try {
      final localDirectory = await _resourceService.getResourceLocalPath(
        ResourceType.audio,
        resourceId,
      );
      final localFile = File('$localDirectory/$fileName');
      if (!await localFile.exists()) {
        throw FileSystemException('Local audio file missing', localFile.path);
      }
      final chapters = await _loadLocalTimings(
        resourceId,
        revision,
        localDirectory,
      );
      final timings = _timingsForChapter(chapters, chapter);
      if (timings == null) {
        throw StateError('No local timings for chapter $chapter');
      }
      return AudioChapterAvailable(
        audioUrl: Uri.file(localFile.path).toString(),
        timings: timings,
      );
    } catch (error, stackTrace) {
      log.debug(
        'Local audio unavailable for $resourceId chapter $chapter; '
        'trying streaming',
        error: error,
        stackTrace: stackTrace,
      );
    }

    try {
      final remoteUrl = await _resourceService.getResourceStreamingUrl(
        ResourceType.audio,
        resourceId,
      );
      final audioUrl = '$remoteUrl/$fileName';
      if (!await _downloadService.checkExistence(audioUrl)) {
        return const AudioChapterUnavailable();
      }
      final chapters = await _loadRemoteTimings(
        resourceId,
        revision,
        remoteUrl,
      );
      final timings = _timingsForChapter(chapters, chapter);
      if (timings == null) {
        return const AudioChapterUnavailable();
      }
      return AudioChapterAvailable(audioUrl: audioUrl, timings: timings);
    } catch (error, stackTrace) {
      log.debug(
        'Streaming audio unavailable for $resourceId chapter $chapter',
        error: error,
        stackTrace: stackTrace,
      );
      return const AudioChapterUnavailable();
    }
  }

  Future<List<List<AudioTiming>>> _loadLocalTimings(
    String resourceId,
    Object revision,
    String localDirectory,
  ) async {
    final cached = _cachedTimings(resourceId, _TimingOrigin.local, revision);
    if (cached != null) return cached;

    final file = File('$localDirectory/timings.bin');
    if (!await file.exists()) {
      throw FileSystemException('Local audio timings missing', file.path);
    }
    final chapters = _parseTimings(await file.readAsBytes());
    _timingCache[(resourceId, _TimingOrigin.local)] = _TimingCacheEntry(
      revision: revision,
      chapters: chapters,
    );
    return chapters;
  }

  Future<List<List<AudioTiming>>> _loadRemoteTimings(
    String resourceId,
    Object revision,
    String remoteUrl,
  ) async {
    final cached = _cachedTimings(resourceId, _TimingOrigin.remote, revision);
    if (cached != null) return cached;

    final bytes = await _downloadService.getBytes('$remoteUrl/timings.bin');
    final chapters = _parseTimings(bytes);
    _timingCache[(resourceId, _TimingOrigin.remote)] = _TimingCacheEntry(
      revision: revision,
      chapters: chapters,
    );
    return chapters;
  }

  List<List<AudioTiming>>? _cachedTimings(
    String resourceId,
    _TimingOrigin origin,
    Object revision,
  ) {
    final key = (resourceId, origin);
    final entry = _timingCache[key];
    if (entry != null && entry.revision == revision) {
      return entry.chapters;
    }
    _timingCache.remove(key);
    return null;
  }

  void _pruneTimingCache(String resourceId, Object revision) {
    _timingCache.removeWhere(
      (key, entry) => key.$1 == resourceId && entry.revision != revision,
    );
  }

  static bool _isAudioAvailable(Resource resource) {
    final details = resource.installableDetails;
    if (details == null) return false;
    if (details.installState == InstallState.installed) return true;
    return details.serverState == ServerState.available;
  }

  static Object _resourceRevision(Resource? resource) {
    final details = resource?.installableDetails;
    return (
      resource?.id,
      resource?.type,
      resource?.resourceName,
      resource?.creatorName,
      resource?.langCode,
      details?.serverState,
      details?.installState,
      details?.serverUpdatedAt,
      details?.localUpdatedAt,
      details?.sha256,
      details?.size,
      details?.url,
    );
  }
}

String _chapterFileName(int chapter) =>
    '${chapter.toString().padLeft(3, '0')}.mp3';

List<AudioTiming>? _timingsForChapter(
  List<List<AudioTiming>> chapters,
  int chapter,
) {
  final index = chapter - 1;
  if (index < 0 || index >= chapters.length) return null;
  return chapters[index];
}

List<List<AudioTiming>> _parseTimings(Uint8List bytes) {
  const endSentinel = 0xFFFFFFFF;
  const stride = 11;
  final buffer = ByteData.sublistView(bytes);

  if (buffer.lengthInBytes % stride != 0) {
    log.warn(
      'Audio timing data length ${buffer.lengthInBytes} is not a '
      'multiple of the $stride-byte record size',
    );
  }

  final recordCount = buffer.lengthInBytes ~/ stride;
  if (recordCount == 0) return [];

  final byChapter = <int, List<AudioTiming>>{};
  var maxChapter = 0;

  for (var i = 0; i < recordCount; i++) {
    final pos = i * stride;
    final book = buffer.getUint8(pos);
    final chapter = buffer.getUint8(pos + 1);
    final verse = buffer.getUint8(pos + 2);
    final verseId = (book * 1000 + chapter) * 1000 + verse;
    final start = buffer.getUint32(pos + 3) / 100;
    final endRaw = buffer.getUint32(pos + 7);
    final end = endRaw == endSentinel ? double.infinity : endRaw / 100;

    (byChapter[chapter] ??= []).add(
      AudioTiming(verseId: verseId, start: start, end: end),
    );

    if (chapter > maxChapter) maxChapter = chapter;
  }

  return List<List<AudioTiming>>.generate(maxChapter, (index) {
    return byChapter[index + 1] ?? const [];
  });
}

enum _TimingOrigin { local, remote }

class _TimingCacheEntry {
  const _TimingCacheEntry({required this.revision, required this.chapters});

  final Object revision;
  final List<List<AudioTiming>> chapters;
}

bool _speakersStatesEqual(AudioSpeakersState a, AudioSpeakersState b) {
  if (a.available != b.available) return false;
  if (a.speakers.length != b.speakers.length) return false;
  for (var i = 0; i < a.speakers.length; i++) {
    if (!_audioResourcesEqual(a.speakers[i], b.speakers[i])) return false;
  }
  return true;
}

bool _audioResourcesEqual(Resource a, Resource b) {
  if (identical(a, b)) return true;
  if (a.id != b.id ||
      a.type != b.type ||
      a.resourceName != b.resourceName ||
      a.creatorName != b.creatorName ||
      a.langCode != b.langCode ||
      a.installableDetails?.serverState != b.installableDetails?.serverState ||
      a.installableDetails?.installState !=
          b.installableDetails?.installState ||
      a.installableDetails?.serverUpdatedAt !=
          b.installableDetails?.serverUpdatedAt ||
      a.installableDetails?.localUpdatedAt !=
          b.installableDetails?.localUpdatedAt ||
      a.installableDetails?.sha256 != b.installableDetails?.sha256 ||
      a.installableDetails?.size != b.installableDetails?.size ||
      a.installableDetails?.url != b.installableDetails?.url) {
    return false;
  }
  return true;
}

const List<String> bookKeys = [
  'Gen',
  'Exo',
  'Lev',
  'Num',
  'Deu',
  'Jos',
  'Jdg',
  'Rut',
  '1Sa',
  '2Sa',
  '1Ki',
  '2Ki',
  '1Ch',
  '2Ch',
  'Ezr',
  'Neh',
  'Est',
  'Job',
  'Psa',
  'Pro',
  'Ecc',
  'Sng',
  'Isa',
  'Jer',
  'Lam',
  'Ezk',
  'Dan',
  'Hos',
  'Jol',
  'Amo',
  'Oba',
  'Jon',
  'Mic',
  'Nam',
  'Hab',
  'Zep',
  'Hag',
  'Zec',
  'Mal',
  'Mat',
  'Mrk',
  'Luk',
  'Jhn',
  'Act',
  'Rom',
  '1Co',
  '2Co',
  'Gal',
  'Eph',
  'Php',
  'Col',
  '1Th',
  '2Th',
  '1Ti',
  '2Ti',
  'Tit',
  'Phm',
  'Heb',
  'Jas',
  '1Pe',
  '2Pe',
  '1Jn',
  '2Jn',
  '3Jn',
  'Jud',
  'Rev',
];
