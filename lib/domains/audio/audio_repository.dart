import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:gbt/domains/resources/download_service.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/rxutils/async_map_latest.dart';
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

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioTiming &&
          verseId == other.verseId &&
          start == other.start &&
          end == other.end;

  @override
  int get hashCode => Object.hash(verseId, start, end);
}

class AudioSpeakersState {
  const AudioSpeakersState({required this.speakers});

  final List<Resource> speakers;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioSpeakersState &&
          _resourceListsEqual(speakers, other.speakers);

  @override
  int get hashCode => Object.hashAll(speakers.map(_resourceRevision));
}

sealed class AudioChapterState {
  const AudioChapterState();
}

class AudioChapterAvailable extends AudioChapterState {
  const AudioChapterAvailable({required this.audioUrl, required this.timings});

  final String audioUrl;
  final List<AudioTiming> timings;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioChapterAvailable &&
          audioUrl == other.audioUrl &&
          _timingsListsEqual(timings, other.timings);

  @override
  int get hashCode => Object.hash(audioUrl, Object.hashAll(timings));
}

class AudioChapterUnavailable extends AudioChapterState {
  const AudioChapterUnavailable();

  @override
  bool operator ==(Object other) => other is AudioChapterUnavailable;

  @override
  int get hashCode => runtimeType.hashCode;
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
      return _singleValueStream(const AudioSpeakersState(speakers: []));
    }

    final testament = testamentForBookId(bookId);
    return _resourceRepository
        .watchResourcesByPath(ResourceType.audio, [
          PathMatcher.exact(testament.key),
          PathMatcher.any(),
        ])
        .map(
          (speakers) =>
              AudioSpeakersState(speakers: List.unmodifiable(speakers)),
        )
        .distinct();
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
      return _singleValueStream(const AudioChapterUnavailable());
    }

    final revisions = _resourceRepository
        .watchResource(ResourceType.audio, resourceId)
        .map(_resourceRevision)
        .distinct();
    return asyncMapLatest(
      revisions,
      (_) => getChapter(source, bookId, chapter),
    );
  }

  Future<AudioChapterState> _loadChapter({
    required String resourceId,
    required int chapter,
    required Object revision,
  }) async {
    final local = await _loadLocalChapter(
      resourceId: resourceId,
      chapter: chapter,
      revision: revision,
    );
    if (local != null) return local;

    final remote = await _loadRemoteChapter(
      resourceId: resourceId,
      chapter: chapter,
      revision: revision,
    );
    return remote ?? const AudioChapterUnavailable();
  }

  Future<AudioChapterAvailable?> _loadLocalChapter({
    required String resourceId,
    required int chapter,
    required Object revision,
  }) async {
    final String localDirectory;
    try {
      localDirectory = await _resourceService.getResourceLocalPath(
        ResourceType.audio,
        resourceId,
      );
    } on ResourceMissingException {
      return null;
    }

    final localFile = File('$localDirectory/${_chapterFileName(chapter)}');
    if (!await localFile.exists()) return null;

    final chapters = await _loadLocalTimings(
      resourceId,
      revision,
      localDirectory,
    );
    if (chapters == null) return null;
    final timings = _timingsForChapter(chapters, chapter);
    if (timings == null) return null;

    return AudioChapterAvailable(
      audioUrl: Uri.file(localFile.path).toString(),
      timings: timings,
    );
  }

  Future<AudioChapterAvailable?> _loadRemoteChapter({
    required String resourceId,
    required int chapter,
    required Object revision,
  }) async {
    try {
      final remoteUrl = await _resourceService.getResourceStreamingUrl(
        ResourceType.audio,
        resourceId,
      );
      final audioUrl = '$remoteUrl/${_chapterFileName(chapter)}';
      if (!await _downloadService.checkExistence(audioUrl)) return null;

      final chapters = await _loadRemoteTimings(
        resourceId,
        revision,
        remoteUrl,
      );
      if (chapters == null) return null;
      final timings = _timingsForChapter(chapters, chapter);
      if (timings == null) return null;

      return AudioChapterAvailable(audioUrl: audioUrl, timings: timings);
    } catch (error, stackTrace) {
      log.debug(
        'Streaming audio unavailable for $resourceId chapter $chapter',
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  Future<List<List<AudioTiming>>?> _loadLocalTimings(
    String resourceId,
    Object revision,
    String localDirectory,
  ) async {
    final cached = _cachedTimings(resourceId, _TimingOrigin.local, revision);
    if (cached != null) return cached;

    final file = File('$localDirectory/timings.bin');
    if (!await file.exists()) return null;
    final chapters = _parseTimings(await file.readAsBytes());
    _timingCache[(resourceId, _TimingOrigin.local)] = _TimingCacheEntry(
      revision: revision,
      chapters: chapters,
    );
    return chapters;
  }

  Future<List<List<AudioTiming>>?> _loadRemoteTimings(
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
}

Object _resourceRevision(Resource? resource) {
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

bool _resourceListsEqual(List<Resource> a, List<Resource> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (_resourceRevision(a[i]) != _resourceRevision(b[i])) return false;
  }
  return true;
}

bool _timingsListsEqual(List<AudioTiming> a, List<AudioTiming> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

Stream<T> _singleValueStream<T>(T value) {
  return Stream<T>.multi((controller) {
    controller.add(value);
    controller.close();
  }, isBroadcast: true);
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
