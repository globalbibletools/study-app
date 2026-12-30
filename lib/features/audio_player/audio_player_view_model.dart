import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gbt/asyncutils/cancellation.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/book_names.dart';
import 'package:gbt/rxutils/subscription_mixin.dart';
import 'package:gbt/domains/bible_core/audio_query_service.dart';
import 'package:gbt/domains/bible_core/audio_timing.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:rxdart/rxdart.dart';

sealed class AudioPlaybackError {
  const AudioPlaybackError(this.reference);

  final Reference? reference;
}

class AudioFileMissingError extends AudioPlaybackError {
  const AudioFileMissingError(super.reference);
}

class AudioUnknownError extends AudioPlaybackError {
  const AudioUnknownError(super.reference);
}

enum AudioRepeatModeType { none, chapter, verse }

enum AudioPlaybackState { loading, playing, paused }

class AudioRepeatMode {
  final AudioRepeatModeType type;
  final int? target;

  const AudioRepeatMode._(this.type) : target = null;

  static const none = AudioRepeatMode._(AudioRepeatModeType.none);
  static const chapter = AudioRepeatMode._(AudioRepeatModeType.chapter);
  AudioRepeatMode.verse(int this.target) : type = AudioRepeatModeType.verse;
}

class SourceSetting {
  final String ot;
  final String nt;

  const SourceSetting({required this.ot, required this.nt});

  String forTestament(Testament testament) =>
      testament == Testament.ot ? ot : nt;

  SourceSetting withTestament(Testament testament, String source) {
    if (testament == Testament.ot) return SourceSetting(ot: source, nt: nt);
    return SourceSetting(ot: ot, nt: source);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SourceSetting && ot == other.ot && nt == other.nt;

  @override
  int get hashCode => Object.hash(ot, nt);
}

typedef _ChapterKey = ({String source, int bookId, int chapter});

sealed class _ChapterWatchEvent {
  const _ChapterWatchEvent(this.key);

  final _ChapterKey key;
}

class _ChapterDataEvent extends _ChapterWatchEvent {
  const _ChapterDataEvent(super.key, this.chapter);

  final AudioChapter chapter;
}

class _ChapterErrorEvent extends _ChapterWatchEvent {
  const _ChapterErrorEvent(super.key, this.error, this.stackTrace);

  final Object error;
  final StackTrace stackTrace;
}

class AudioPlayerViewModel extends ChangeNotifier with SubscriptionMixin {
  var isVisible = false;
  void setVisibility(bool isVisible) {
    this.isVisible = isVisible;
    notifyListeners();
  }

  var repeatMode = AudioRepeatMode.none;
  void setRepeatMode(AudioRepeatMode mode) {
    if (repeatMode == mode) return;

    repeatMode = mode;
    notifyListeners();
  }

  var audioSource = const SourceSetting(ot: 'RDB', nt: 'TK');
  void setAudioSource(SourceSetting source) {
    if (audioSource == source) return;

    audioSource = source;
    notifyListeners();
  }

  Testament? get testament {
    final ref = reference.value;
    if (ref == null) return null;
    return AudioQueryService.testamentForBookId(ref.bookId);
  }

  Map<Testament, List<Resource>> speakers = const {};

  AudioPlaybackError? error;
  void setError(AudioPlaybackError? error) {
    if (this.error == error) return;

    this.error = error;
    notifyListeners();
  }

  double get speed => player.speed;
  Future<void> setSpeed(double speed) async {
    if (speed == player.speed) return;

    try {
      await player.setSpeed(speed);
      notifyListeners();
    } catch (error, stackTrace) {
      log.error(
        'Failed to set audio playback speed to $speed',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  var playbackState = AudioPlaybackState.paused;
  void setPlaybackState(AudioPlaybackState state) {
    if (state == playbackState) return;

    playbackState = state;
    notifyListeners();
  }

  final reference = ValueNotifier<Reference?>(null);
  void setReference(Reference? reference) {
    if (this.reference.value == reference) return;

    this.reference.value = reference;
    notifyListeners();
  }

  late final Stream<
    ({Duration? duration, Duration buffered, Duration position})
  >
  playback;

  final player = AudioPlayer();

  final _bibleNavigation = getIt<BibleNavigation>();
  final _audioQueryService = getIt<AudioQueryService>();
  Reference? _chapterReference;
  List<AudioTiming> _timings = [];

  Future<void> _loadSpeakers() async {
    try {
      final loaded = await _audioQueryService.getSpeakers();
      speakers = Map<Testament, List<Resource>>.unmodifiable({
        for (final entry in loaded.entries)
          entry.key: List<Resource>.unmodifiable(entry.value),
      });
      notifyListeners();
    } catch (error, stackTrace) {
      log.error(
        'Failed to load audio speakers',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  final _chapterRequests = StreamController<_ChapterKey?>.broadcast();
  _ChapterKey? _chapterWatchKey;
  bool _chapterWatchEventSeen = false;

  AppLocalizations? _localizations;
  void setLocalizations(AppLocalizations localizations) {
    _localizations = localizations;
  }

  AudioPlayerViewModel() {
    playback = Rx.combineLatest3(
      player.durationStream,
      player.bufferedPositionStream,
      player.positionStream,
      (duration, buffered, position) =>
          (duration: duration, buffered: buffered, position: position),
    );

    subscribeStream(player.positionStream, _positionStreamHandler);
    subscribeStream(player.playerStateStream, _playerStateStreamHandler);
    subscribeStream(player.errorStream, _errorStreamHandler);
    subscribeStream(
      _chapterRequests.stream.switchMap<_ChapterWatchEvent>((key) {
        if (key == null) return const Stream.empty();
        return _audioQueryService
            .watchChapter(key.source, key.bookId, key.chapter)
            .transform(
              StreamTransformer<AudioChapter, _ChapterWatchEvent>.fromHandlers(
                handleData: (chapter, sink) =>
                    sink.add(_ChapterDataEvent(key, chapter)),
                handleError: (error, stackTrace, sink) =>
                    sink.add(_ChapterErrorEvent(key, error, stackTrace)),
              ),
            );
      }),
      _onChapterEvent,
    );
    unawaited(_loadSpeakers());
  }

  Future<void> changeRepeatMode(AudioRepeatModeType mode) async {
    if (!isVisible) return;

    switch (mode) {
      case AudioRepeatModeType.none:
        setRepeatMode(AudioRepeatMode.none);
        break;
      case AudioRepeatModeType.chapter:
        setRepeatMode(AudioRepeatMode.chapter);
        break;
      case AudioRepeatModeType.verse:
        if (reference.value case final reference?) {
          setRepeatMode(AudioRepeatMode.verse(reference.verse));
        }
        break;
    }
  }

  Future<void> changeSource(String source) async {
    if (!isVisible) return;

    final testament = this.testament;
    if (testament == null) return;

    await _reload(
      source: audioSource.withTestament(testament, source),
      newReference: reference.value,
    );
  }

  Future<void> openAt(Reference reference) async {
    setVisibility(true);
    await jumpTo(reference);
  }

  Future<void> close() async {
    setVisibility(false);
    _reloadScope.cancelAll();
    _clearChapterWatch();
    await _reset();
  }

  Future<void> play() async {
    if (!isVisible) return;

    try {
      await player.play();
    } catch (error, stackTrace) {
      log.error('Failed to play audio', error: error, stackTrace: stackTrace);
    }
  }

  Future<void> pause() async {
    if (!isVisible) return;

    try {
      await player.pause();
    } catch (error, stackTrace) {
      log.error('Failed to pause audio', error: error, stackTrace: stackTrace);
    }
  }

  Future<void> seek(Duration position) async {
    if (!isVisible) return;

    try {
      await player.seek(position);
    } catch (error, stackTrace) {
      log.error(
        'Failed to seek audio to $position',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> jumpTo(Reference reference) async {
    if (!isVisible) return;

    await _reload(source: audioSource, newReference: reference);
  }

  Future<void> jumpToNext() async {
    if (!isVisible) return;

    final reference = this.reference.value;
    if (reference == null) return;

    final nextReference = _resolveNextVerse(reference);

    // End of the Bible.
    if (nextReference == null) {
      return;
    }

    await jumpTo(nextReference);
  }

  Future<void> jumpToPrev() async {
    if (!isVisible) return;

    final reference = this.reference.value;
    if (reference == null) return;

    final timing = _referenceToTiming(reference);
    if (timing == null) return;

    // If we're more than a second into the current verse, restart it.
    final shouldRestartVerse =
        (player.position.inMilliseconds / 1000) - timing.start > 1;
    if (shouldRestartVerse) {
      await _seekToReference(reference);
      return;
    }

    final prevReference = _resolvePrevVerse(reference);

    // Beginning of the Bible, nothing to back up to.
    if (prevReference == null) {
      return;
    }

    await jumpTo(prevReference);
  }

  Future<void> _playerStateStreamHandler(PlayerState state) async {
    try {
      if (state.processingState == ProcessingState.idle) return;
      if (state.processingState != ProcessingState.completed) {
        if (state.processingState != ProcessingState.ready) {
          setPlaybackState(AudioPlaybackState.loading);
        } else if (state.playing) {
          setPlaybackState(AudioPlaybackState.playing);
        } else {
          setPlaybackState(AudioPlaybackState.paused);
        }
        return;
      }

      final reference = this.reference.value;
      if (reference == null) return;

      switch (repeatMode.type) {
        case AudioRepeatModeType.none:
          final nextReference = _resolveNextVerse(reference);

          // End of the Bible, nothing to continue to.
          if (nextReference == null) {
            await player.stop();
            break;
          }

          // The next verse is within the chapter, so there is a hole in the audio.
          if (nextReference.bookId == reference.bookId &&
              nextReference.chapter == reference.chapter) {
            await player.pause();
            break;
          }

          await _reload(source: audioSource, newReference: nextReference);
          break;
        case AudioRepeatModeType.chapter:
          await _seekToReference(
            Reference(
              bookId: reference.bookId,
              chapter: reference.chapter,
              verse: 1,
            ),
          );
          break;
        default:
          break;
      }
    } on CancelledError {
      return;
    } catch (error, stackTrace) {
      log.error(
        'Failed to handle audio player state change: $state',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  static const int _interruptedErrorCode = 10000000;

  Future<void> _errorStreamHandler(Object error) async {
    if (error is PlayerException && error.code == _interruptedErrorCode) {
      log.info('Audio load interrupted by a newer one', error: error);
      return;
    }

    log.error('Audio player error', error: error);
    await _reset(
      reference: reference.value,
      error: AudioUnknownError(reference.value),
    );
  }

  Future<void> _positionStreamHandler(Duration? position) async {
    try {
      if (position == null) {
        setReference(null);
        return;
      }

      final reference = _positionToReference(position);
      setReference(reference);

      if (repeatMode.type != AudioRepeatModeType.verse) return;

      final targetVerse = repeatMode.target;
      if (reference == null || targetVerse == null) return;

      final targetReference = Reference(
        bookId: reference.bookId,
        chapter: reference.chapter,
        verse: targetVerse,
      );

      final timing = _referenceToTiming(targetReference);
      if (timing == null) return;

      final beforeStart = position.inMilliseconds < timing.start * 1000;
      final pastEnd = position.inMilliseconds - (timing.end * 1000) >= -1;
      if (!beforeStart && !pastEnd) return;

      await _seekToReference(targetReference);
    } catch (error, stackTrace) {
      log.error(
        'Failed to handle audio position update: $position',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _reset({Reference? reference, AudioPlaybackError? error}) async {
    try {
      await player.clearAudioSources();
    } catch (e, stackTrace) {
      log.error(
        'Failed to clear audio sources',
        error: e,
        stackTrace: stackTrace,
      );
    }
    setReference(reference);
    setError(error);
    setPlaybackState(AudioPlaybackState.paused);
    _timings = [];
    _chapterReference = null;
  }

  final _reloadScope = CancellationScope();

  void _watchChapter(String source, int bookId, int chapter) {
    final key = (source: source, bookId: bookId, chapter: chapter);
    if (_chapterWatchKey == key) return;
    _chapterWatchKey = key;
    _chapterWatchEventSeen = false;
    _chapterRequests.add(key);
  }

  void _clearChapterWatch() {
    if (_chapterWatchKey == null) return;
    _chapterWatchKey = null;
    _chapterWatchEventSeen = false;
    if (!_chapterRequests.isClosed) _chapterRequests.add(null);
  }

  void _onChapterEvent(_ChapterWatchEvent event) {
    if (_chapterWatchKey != event.key) return;
    final initial = !_chapterWatchEventSeen;
    _chapterWatchEventSeen = true;
    if (event is _ChapterErrorEvent && event.error is! AudioMissingException) {
      log.error(
        'Failed to watch audio chapter',
        error: event.error,
        stackTrace: event.stackTrace,
      );
    }
    if (initial) return;
    final ref = reference.value;
    if (ref == null) return;
    unawaited(
      _reload(source: audioSource, newReference: ref, force: true).then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) {
          if (error is CancelledError) return;
          log.error(
            'Failed to reload audio after chapter data changed',
            error: error,
            stackTrace: stackTrace,
          );
        },
      ),
    );
  }

  Future<void> _reload({
    required SourceSetting source,
    required Reference? newReference,
    bool force = false,
  }) {
    return _reloadScope.run((guard) async {
      if (repeatMode.type == AudioRepeatModeType.verse) {
        if (newReference == null) {
          setRepeatMode(AudioRepeatMode.none);
        } else {
          setRepeatMode(AudioRepeatMode.verse(newReference.verse));
        }
      }

      if (newReference == null) {
        setAudioSource(source);
        _clearChapterWatch();
        await guard(_reset());
        return;
      }

      final nextTestament = AudioQueryService.testamentForBookId(
        newReference.bookId,
      );
      final prevReference = reference.value;

      final oldSource = audioSource;
      setAudioSource(source);

      final activeSource = source.forTestament(nextTestament);
      _watchChapter(activeSource, newReference.bookId, newReference.chapter);
      final needsReload =
          prevReference?.bookId != newReference.bookId ||
          prevReference?.chapter != newReference.chapter ||
          activeSource != oldSource.forTestament(nextTestament);
      if (!needsReload && !force) {
        await guard(_seekToReference(newReference));
        return;
      }

      final AudioChapter chapter;
      try {
        chapter = await guard(
          _audioQueryService.getChapter(
            activeSource,
            newReference.bookId,
            newReference.chapter,
          ),
        );
      } on AudioMissingException {
        await guard(
          _reset(
            reference: newReference,
            error: AudioFileMissingError(newReference),
          ),
        );
        return;
      } on CancelledError {
        rethrow;
      } catch (error, stackTrace) {
        log.error(
          'Failed to load audio chapter data for '
          'source $activeSource, book ${newReference.bookId}, '
          'chapter ${newReference.chapter}',
          error: error,
          stackTrace: stackTrace,
        );
        await guard(
          _reset(
            reference: newReference,
            error: AudioUnknownError(newReference),
          ),
        );
        return;
      }

      final audioUrl = chapter.audioUrl;
      setError(null);
      _timings = chapter.timings;
      _chapterReference = Reference(
        bookId: newReference.bookId,
        chapter: newReference.chapter,
        verse: 1,
      );

      final l = _localizations;
      final title = l == null
          ? "Bible"
          : "${bookNameFromLocalizations(l, newReference.bookId)} ${newReference.chapter}";

      final wasPlaying = player.playing;
      try {
        await guard(player.stop());
        await guard(
          player.setAudioSource(
            AudioSource.uri(
              Uri.parse(audioUrl),
              tag: MediaItem(id: audioUrl, title: title),
            ),
          ),
        );
      } on CancelledError {
        rethrow;
      } on PlayerInterruptedException {
        return;
      } catch (error, stackTrace) {
        log.error(
          'Failed to load audio from $audioUrl',
          error: error,
          stackTrace: stackTrace,
        );
        await guard(
          _reset(
            reference: newReference,
            error: AudioUnknownError(newReference),
          ),
        );
        return;
      }

      await guard(_seekToReference(newReference));
      setReference(newReference);

      if (wasPlaying) {
        try {
          await guard(player.play());
        } on CancelledError {
          rethrow;
        } catch (error, stackTrace) {
          log.error(
            'Failed to resume audio playback after reloading $audioUrl',
            error: error,
            stackTrace: stackTrace,
          );
        }
      }
    });
  }

  AudioTiming? _referenceToTiming(Reference reference) {
    if (reference.verse < 1 || reference.verse > _timings.length) {
      return null;
    }
    try {
      return _timings.firstWhere((t) => t.verseNumber == reference.verse);
    } catch (error) {
      return null;
    }
  }

  Future<void> _seekToReference(Reference reference) async {
    final timing = _referenceToTiming(reference);
    if (timing != null) {
      try {
        await player.seek(
          Duration(milliseconds: (timing.start * 1000).toInt()),
        );
      } catch (error, stackTrace) {
        log.error(
          'Failed to seek audio to reference '
          '${reference.bookId}:${reference.chapter}:${reference.verse}',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
  }

  Reference? _resolveNextVerse(Reference current) {
    final verseCount = _bibleNavigation.getVerseCount(
      current.bookId,
      current.chapter,
    );
    if (current.verse < verseCount) {
      return Reference(
        bookId: current.bookId,
        chapter: current.chapter,
        verse: current.verse + 1,
      );
    }

    final nextChapter = _bibleNavigation.getNextChapter(
      ChapterIdentifier(current.bookId, current.chapter),
    );
    if (nextChapter == null) return null;

    return Reference(
      bookId: nextChapter.bookId,
      chapter: nextChapter.chapter,
      verse: 1,
    );
  }

  Reference? _resolvePrevVerse(Reference current) {
    if (current.verse > 1) {
      return Reference(
        bookId: current.bookId,
        chapter: current.chapter,
        verse: current.verse - 1,
      );
    }

    final prevChapter = _bibleNavigation.getPreviousChapter(
      ChapterIdentifier(current.bookId, current.chapter),
    );
    if (prevChapter == null) return null;

    final lastVerse = _bibleNavigation.getVerseCount(
      prevChapter.bookId,
      prevChapter.chapter,
    );
    return Reference(
      bookId: prevChapter.bookId,
      chapter: prevChapter.chapter,
      verse: lastVerse,
    );
  }

  Reference? _positionToReference(Duration position) {
    final chapterReference = _chapterReference;
    if (chapterReference == null) return null;

    try {
      final timing = _timings.reversed.firstWhere(
        (t) => t.start * 1000 <= position.inMilliseconds,
      );

      return Reference(
        bookId: chapterReference.bookId,
        chapter: chapterReference.chapter,
        verse: timing.verseNumber,
      );
    } catch (err) {
      return null;
    }
  }

  @override
  Future<void> dispose() async {
    _reloadScope.cancelAll();
    _clearChapterWatch();
    disposeSubscriptions();
    await _chapterRequests.close();

    super.dispose();

    try {
      await player.dispose();
    } catch (error, stackTrace) {
      log.error(
        'Error occurred disposing the audio player view model',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}
