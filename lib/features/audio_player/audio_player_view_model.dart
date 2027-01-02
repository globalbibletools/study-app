import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gbt/asyncutils/cancellation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/asyncutils/serialized_commands_mixin.dart';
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

class _ChapterRequest {
  _ChapterRequest({
    required this.source,
    required this.bookId,
    required this.chapter,
    required this.reference,
  });

  final String source;
  final int bookId;
  final int chapter;
  final Reference reference;
  final token = CancellationToken();
  final completer = Completer<void>();

  _ChapterKey get key => (source: source, bookId: bookId, chapter: chapter);
}

sealed class _ChapterWatchEvent {
  const _ChapterWatchEvent(this.request);

  final _ChapterRequest request;
}

class _ChapterDataEvent extends _ChapterWatchEvent {
  const _ChapterDataEvent(super.request, this.chapter);

  final AudioChapter? chapter;
}

class _ChapterErrorEvent extends _ChapterWatchEvent {
  const _ChapterErrorEvent(super.request, this.error, this.stackTrace);

  final Object error;
  final StackTrace stackTrace;
}

class AudioPlayerViewModel extends ChangeNotifier
    with SerializedCommandsMixin, SubscriptionMixin {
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

  Reference? get _activeReference => _currentRequest != null && !_loadApplied
      ? (_desiredReference ?? _currentRequest!.reference)
      : reference.value;

  Testament? get testament {
    final ref = _activeReference;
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
  Future<void> setSpeed(double speed) {
    return _runCommand(() async {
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
    });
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

  final AudioPlayer player;

  final _bibleNavigation = getIt<BibleNavigation>();
  final _audioQueryService = getIt<AudioQueryService>();
  Reference? _chapterReference;
  Reference? _desiredReference;
  List<AudioTiming> _timings = [];

  Future<void> _loadSpeakers() async {
    try {
      final loaded = await _audioQueryService.getSpeakers();
      await run(() async {
        speakers = Map<Testament, List<Resource>>.unmodifiable({
          for (final entry in loaded.entries)
            entry.key: List<Resource>.unmodifiable(entry.value),
        });
        notifyListeners();
      });
    } on SerialQueueClosed {
      return;
    } catch (error, stackTrace) {
      log.error(
        'Failed to load audio speakers',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  final _chapterRequests = StreamController<_ChapterRequest?>.broadcast();
  _ChapterRequest? _currentRequest;
  bool _loadApplied = false;

  AppLocalizations? _localizations;
  void setLocalizations(AppLocalizations localizations) {
    _localizations = localizations;
  }

  AudioPlayerViewModel({AudioPlayer? audioPlayer})
    : player = audioPlayer ?? AudioPlayer() {
    playback = Rx.combineLatest3(
      player.durationStream,
      player.bufferedPositionStream,
      player.positionStream,
      (duration, buffered, position) =>
          (duration: duration, buffered: buffered, position: position),
    );

    subscribeStream(player.positionStream, (position) {
      _enqueue(() => _positionStreamHandler(position));
    });
    subscribeStream(player.playerStateStream, (state) {
      _enqueue(() => _playerStateStreamHandler(state));
    });
    subscribeStream(player.errorStream, (error) {
      _enqueue(() => _errorStreamHandler(error));
    });
    subscribeStream(
      _chapterRequests.stream.switchMap<_ChapterWatchEvent>((request) {
        if (request == null) return const Stream<_ChapterWatchEvent>.empty();
        return _audioQueryService
            .watchChapter(request.source, request.bookId, request.chapter)
            .transform(
              StreamTransformer<AudioChapter?, _ChapterWatchEvent>.fromHandlers(
                handleData: (chapter, sink) =>
                    sink.add(_ChapterDataEvent(request, chapter)),
                handleError: (error, stackTrace, sink) =>
                    sink.add(_ChapterErrorEvent(request, error, stackTrace)),
              ),
            );
      }),
      (event) => _enqueue(() => _applyChapterEvent(event)),
    );
    unawaited(_loadSpeakers());
  }

  Future<void> changeRepeatMode(AudioRepeatModeType mode) {
    return _runCommand(() async {
      if (!isVisible) return;

      switch (mode) {
        case AudioRepeatModeType.none:
          setRepeatMode(AudioRepeatMode.none);
          break;
        case AudioRepeatModeType.chapter:
          setRepeatMode(AudioRepeatMode.chapter);
          break;
        case AudioRepeatModeType.verse:
          if (_activeReference case final reference?) {
            setRepeatMode(AudioRepeatMode.verse(reference.verse));
          }
          break;
      }
    });
  }

  Future<void> changeSource(String source) async {
    await _reloadAndAwait(swallowCancelled: true, () async {
      if (!isVisible) return null;

      final reference = _activeReference;
      if (reference == null) return null;

      final testament = AudioQueryService.testamentForBookId(reference.bookId);
      return _reload(
        source: audioSource.withTestament(testament, source),
        newReference: reference,
      );
    });
  }

  Future<void> openAt(Reference reference) async {
    await _reloadAndAwait(() async {
      setVisibility(true);
      return _reload(source: audioSource, newReference: reference);
    });
  }

  Future<void> close() {
    return _runCommand(() async {
      setVisibility(false);
      _cancelCurrentRequest();
      if (!_chapterRequests.isClosed) _chapterRequests.add(null);
      await _reset();
    });
  }

  Future<void> play() {
    return _runCommand(() async {
      if (!isVisible) return;
      if (playbackState == AudioPlaybackState.loading) return;
      _startPlayback('Failed to play audio');
    });
  }

  Future<void> pause() {
    return _runCommand(() async {
      if (!isVisible) return;
      if (playbackState == AudioPlaybackState.loading) return;

      try {
        await player.pause();
      } catch (error, stackTrace) {
        log.error(
          'Failed to pause audio',
          error: error,
          stackTrace: stackTrace,
        );
      }
    });
  }

  Future<void> seek(Duration position) {
    return _runCommand(() async {
      if (!isVisible) return;
      if (playbackState == AudioPlaybackState.loading) return;

      try {
        await player.seek(position);
      } catch (error, stackTrace) {
        log.error(
          'Failed to seek audio to $position',
          error: error,
          stackTrace: stackTrace,
        );
      }
    });
  }

  Future<void> jumpTo(Reference reference) async {
    await _reloadAndAwait(swallowCancelled: true, () async {
      if (!isVisible) return null;
      return _reload(source: audioSource, newReference: reference);
    });
  }

  Future<void> jumpToNext() async {
    await _reloadAndAwait(swallowCancelled: true, () async {
      if (!isVisible) return null;

      final reference = _activeReference;
      if (reference == null) return null;

      final nextReference = _resolveNextVerse(reference);

      // End of the Bible.
      if (nextReference == null) return null;

      return _reload(source: audioSource, newReference: nextReference);
    });
  }

  Future<void> jumpToPrev() async {
    await _reloadAndAwait(swallowCancelled: true, () async {
      if (!isVisible) return null;

      final reference = _activeReference;
      if (reference == null) return null;

      final timing = _referenceToTiming(reference);
      final shouldRestartVerse =
          timing != null &&
          playbackState != AudioPlaybackState.loading &&
          (player.position.inMilliseconds / 1000) - timing.start > 1;
      if (shouldRestartVerse) {
        await _seekToReference(reference);
        return null;
      }

      final prevReference = _resolvePrevVerse(reference);

      // Beginning of the Bible, nothing to back up to.
      if (prevReference == null) return null;

      return _reload(source: audioSource, newReference: prevReference);
    });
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
        if (_currentRequest == null) setReference(null);
        return;
      }
      if (playbackState == AudioPlaybackState.loading) return;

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
    _desiredReference = reference;
    setError(error);
    setPlaybackState(AudioPlaybackState.paused);
    _timings = [];
    _chapterReference = null;
  }

  void _cancelCurrentRequest() {
    final request = _currentRequest;
    _currentRequest = null;
    if (request == null) return;
    request.token.cancel();
    if (!request.completer.isCompleted) {
      request.completer.completeError(CancelledError(request.token));
    }
  }

  Future<_ChapterRequest?> _reload({
    required SourceSetting source,
    required Reference newReference,
  }) async {
    if (repeatMode.type == AudioRepeatModeType.verse) {
      setRepeatMode(AudioRepeatMode.verse(newReference.verse));
    }

    final nextTestament = AudioQueryService.testamentForBookId(
      newReference.bookId,
    );
    setAudioSource(source);
    final activeSource = source.forTestament(nextTestament);
    final key = (
      source: activeSource,
      bookId: newReference.bookId,
      chapter: newReference.chapter,
    );

    final current = _currentRequest;
    if (current != null && current.key == key) {
      _desiredReference = newReference;
      if (_loadApplied) await _seekToReference(newReference);
      return current;
    }

    _cancelCurrentRequest();
    final request = _ChapterRequest(
      source: activeSource,
      bookId: newReference.bookId,
      chapter: newReference.chapter,
      reference: newReference,
    );
    _currentRequest = request;
    _desiredReference = newReference;
    _loadApplied = false;
    _timings = [];
    _chapterReference = null;
    setError(null);
    setPlaybackState(AudioPlaybackState.loading);
    if (!_chapterRequests.isClosed) _chapterRequests.add(request);
    try {
      await player.stop();
    } catch (error, stackTrace) {
      log.error(
        'Failed to stop audio before loading a chapter',
        error: error,
        stackTrace: stackTrace,
      );
    }
    return request;
  }

  Future<void> _applyChapterEvent(_ChapterWatchEvent event) async {
    final request = event.request;
    if (!identical(request, _currentRequest)) return;
    final firstResult = !_loadApplied;
    final targetReference = firstResult
        ? (_desiredReference ?? request.reference)
        : (reference.value ?? _desiredReference ?? request.reference);

    switch (event) {
      case _ChapterDataEvent(:final chapter):
        if (chapter == null) {
          await _reset(
            reference: targetReference,
            error: AudioFileMissingError(targetReference),
          );
        } else {
          await _applyChapter(request, chapter, targetReference);
        }
      case _ChapterErrorEvent(:final error, :final stackTrace):
        log.error(
          'Failed to watch audio chapter for source ${request.source}, '
          'book ${request.bookId}, chapter ${request.chapter}',
          error: error,
          stackTrace: stackTrace,
        );
        await _reset(
          reference: targetReference,
          error: AudioUnknownError(targetReference),
        );
    }

    if (!identical(request, _currentRequest)) return;
    if (firstResult) {
      _loadApplied = true;
      _desiredReference = targetReference;
    }
    if (!request.completer.isCompleted) request.completer.complete();
  }

  Future<void> _applyChapter(
    _ChapterRequest request,
    AudioChapter chapter,
    Reference targetReference,
  ) async {
    final audioUrl = chapter.audioUrl;
    final title = _chapterTitle(request);
    final wasPlaying = player.playing;
    try {
      await player.stop();
      await player.setAudioSource(
        AudioSource.uri(
          Uri.parse(audioUrl),
          tag: MediaItem(id: audioUrl, title: title),
        ),
      );
    } catch (error, stackTrace) {
      log.error(
        'Failed to load audio from $audioUrl',
        error: error,
        stackTrace: stackTrace,
      );
      await _reset(
        reference: targetReference,
        error: AudioUnknownError(targetReference),
      );
      return;
    }

    setError(null);
    _timings = chapter.timings;
    _chapterReference = Reference(
      bookId: request.bookId,
      chapter: request.chapter,
      verse: 1,
    );
    setReference(targetReference);
    await _seekToReference(targetReference);
    if (wasPlaying) _startPlayback('Failed to resume audio playback');
    setPlaybackState(
      wasPlaying ? AudioPlaybackState.playing : AudioPlaybackState.paused,
    );
  }

  String _chapterTitle(_ChapterRequest request) {
    final l = _localizations;
    if (l == null) return 'Bible';
    return '${bookNameFromLocalizations(l, request.bookId)} ${request.chapter}';
  }

  void _startPlayback(String failureMessage) {
    unawaited(() async {
      try {
        await player.play();
      } catch (error, stackTrace) {
        log.error(failureMessage, error: error, stackTrace: stackTrace);
      }
    }());
  }

  void _enqueue(Future<void> Function() action) {
    unawaited(
      run<void>(action).then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) {
          if (error is SerialQueueClosed) return;
          log.error(
            'Failed to handle audio player event',
            error: error,
            stackTrace: stackTrace,
          );
        },
      ),
    );
  }

  Future<void> _runCommand(Future<void> Function() action) async {
    try {
      await run<void>(action);
    } on SerialQueueClosed {
      return;
    }
  }

  Future<void> _reloadAndAwait(
    Future<_ChapterRequest?> Function() action, {
    bool swallowCancelled = false,
  }) async {
    final _ChapterRequest? request;
    try {
      request = await run<_ChapterRequest?>(action);
    } on SerialQueueClosed {
      return;
    }
    if (request == null) return;
    try {
      await request.completer.future;
    } on CancelledError {
      if (!swallowCancelled) rethrow;
    }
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
  void disposeInputs() {
    _cancelCurrentRequest();
    disposeSubscriptions();
  }

  @override
  void disposeResources() {
    if (!_chapterRequests.isClosed) {
      unawaited(_chapterRequests.close());
    }
    unawaited(() async {
      try {
        await player.dispose();
      } catch (error, stackTrace) {
        log.error(
          'Error occurred disposing the audio player view model',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }());
  }
}
