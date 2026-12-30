import 'dart:async';
import 'dart:io';

import 'package:gbt/domains/bible_core/audio_timing.dart';
import 'package:gbt/domains/bible_core/audio_timing_database.dart';

import 'package:gbt/domains/resources/download_service.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:rxdart/rxdart.dart';

enum Testament {
  ot('OT'),
  nt('NT');

  final String key;
  const Testament(this.key);
}

class AudioMissingException implements Exception {
  const AudioMissingException(this.source, this.bookId, this.chapter);

  final String source;
  final int bookId;
  final int chapter;

  @override
  String toString() =>
      'AudioMissingException: source=$source, bookId=$bookId, '
      'chapter=$chapter';
}

class AudioChapter {
  const AudioChapter({required this.audioUrl, required this.timings});

  final String audioUrl;
  final List<AudioTiming> timings;
}

class AudioQueryService {
  static const int _newTestamentStartBookId = 40;

  final _resourceQueryService = getIt<ResourceQueryService>();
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

  Future<Map<Testament, List<Resource>>> getSpeakers() async {
    final result = <Testament, List<Resource>>{};
    for (final testament in Testament.values) {
      final speakers = await _resourceQueryService.getResourcesByPath(
        ResourceType.audio,
        [PathMatcher.exact(testament.key), PathMatcher.any()],
      );
      result[testament] = List.unmodifiable(speakers);
    }
    return result;
  }

  Future<AudioChapter> getChapter(
    String source,
    int bookId,
    int chapter,
  ) async {
    final resourceId = buildResourceId(source, bookId);
    if (resourceId == null) {
      throw AudioMissingException(source, bookId, chapter);
    }

    try {
      final resource = await _resourceQueryService.getResource(
        ResourceType.audio,
        resourceId,
      );
      final revision = _resourceRevision(resource);
      _pruneTimingCache(resourceId, revision);
      return await _loadChapter(
        source: source,
        resourceId: resourceId,
        bookId: bookId,
        chapter: chapter,
        revision: revision,
      );
    } on AudioMissingException {
      rethrow;
    } catch (error, stackTrace) {
      log.error(
        'Failed to load audio chapter data for $resourceId',
        error: error,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Stream<AudioChapter> watchChapter(String source, int bookId, int chapter) {
    final resourceId = buildResourceId(source, bookId);
    if (resourceId == null) {
      return Rx.defer(
        () => Stream<AudioChapter>.error(
          AudioMissingException(source, bookId, chapter),
        ),
        reusable: true,
      );
    }

    return Rx.defer(
      () => _resourceQueryService
          .watchResource(ResourceType.audio, resourceId)
          .map(_resourceRevision)
          .distinct()
          .switchMap(
            (_) => Stream<AudioChapter>.fromFuture(
              getChapter(source, bookId, chapter),
            ),
          ),
      reusable: true,
    );
  }

  Future<AudioChapter> _loadChapter({
    required String source,
    required String resourceId,
    required int bookId,
    required int chapter,
    required String? revision,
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
      final timingsDatabase = await _loadLocalTimings(
        resourceId,
        revision,
        localDirectory,
      );
      final timings = timingsDatabase.getTimingsForChapter(chapter - 1);
      if (timings == null) {
        throw StateError('No local timings for chapter $chapter');
      }
      return AudioChapter(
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
        throw AudioMissingException(source, bookId, chapter);
      }
      final timingsDatabase = await _loadRemoteTimings(
        resourceId,
        revision,
        remoteUrl,
      );
      final timings = timingsDatabase.getTimingsForChapter(chapter - 1);
      if (timings == null) {
        throw AudioMissingException(source, bookId, chapter);
      }
      return AudioChapter(audioUrl: audioUrl, timings: timings);
    } on AudioMissingException {
      rethrow;
    } on HttpNotFoundException catch (error, stackTrace) {
      log.debug(
        'Streaming audio unavailable for $resourceId chapter $chapter',
        error: error,
        stackTrace: stackTrace,
      );
      throw AudioMissingException(source, bookId, chapter);
    } catch (error, stackTrace) {
      log.debug(
        'Streaming audio unavailable for $resourceId chapter $chapter',
        error: error,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Future<AudioTimingDatabase> _loadLocalTimings(
    String resourceId,
    String? revision,
    String localDirectory,
  ) async {
    final cached = _cachedTimings(resourceId, _TimingOrigin.local, revision);
    if (cached != null) return cached;

    final file = File('$localDirectory/timings.bin');
    if (!await file.exists()) {
      throw FileSystemException('Local audio timings missing', file.path);
    }
    final timings = AudioTimingDatabase(await file.readAsBytes());
    _timingCache[(resourceId, _TimingOrigin.local)] = _TimingCacheEntry(
      revision: revision,
      database: timings,
    );
    return timings;
  }

  Future<AudioTimingDatabase> _loadRemoteTimings(
    String resourceId,
    String? revision,
    String remoteUrl,
  ) async {
    final cached = _cachedTimings(resourceId, _TimingOrigin.remote, revision);
    if (cached != null) return cached;

    final bytes = await _downloadService.getBytes('$remoteUrl/timings.bin');
    final timings = AudioTimingDatabase(bytes);
    _timingCache[(resourceId, _TimingOrigin.remote)] = _TimingCacheEntry(
      revision: revision,
      database: timings,
    );
    return timings;
  }

  AudioTimingDatabase? _cachedTimings(
    String resourceId,
    _TimingOrigin origin,
    String? revision,
  ) {
    final key = (resourceId, origin);
    final entry = _timingCache[key];
    if (entry != null && entry.revision == revision) {
      return entry.database;
    }
    _timingCache.remove(key);
    return null;
  }

  void _pruneTimingCache(String resourceId, String? revision) {
    _timingCache.removeWhere(
      (key, entry) => key.$1 == resourceId && entry.revision != revision,
    );
  }

  static String? _resourceRevision(Resource? resource) {
    return resource?.installableDetails?.localUpdatedAt;
  }
}

String _chapterFileName(int chapter) =>
    '${chapter.toString().padLeft(3, '0')}.mp3';

enum _TimingOrigin { local, remote }

class _TimingCacheEntry {
  const _TimingCacheEntry({required this.revision, required this.database});

  final String? revision;
  final AudioTimingDatabase database;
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
