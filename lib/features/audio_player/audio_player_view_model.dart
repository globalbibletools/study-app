import 'dart:async';
import 'package:gbt/asyncutils/cancellation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/audio/audio_repository.dart';
import 'package:gbt/domains/original_text/bible_navigation.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/book_names.dart';
import 'package:gbt/rxutils/combine_streams.dart';
import 'package:gbt/rxutils/subscription_mixin.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:signals_flutter/signals_flutter.dart';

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
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioRepeatMode && type == other.type && target == other.target;
  @override
  int get hashCode => Object.hash(type, target);
}

class SourceSetting {
  final String ot, nt;
  const SourceSetting({required this.ot, required this.nt});
  String forTestament(Testament testament) =>
      testament == Testament.ot ? ot : nt;
  SourceSetting withTestament(Testament t, String source) => t == Testament.ot
      ? SourceSetting(ot: source, nt: nt)
      : SourceSetting(ot: ot, nt: source);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SourceSetting && ot == other.ot && nt == other.nt;
  @override
  int get hashCode => Object.hash(ot, nt);
}

typedef _ChapterKey = ({String source, int bookId, int chapter});
typedef _SpeakersItem = ({int key, AudioSpeakersState value});
typedef _ChapterItem = ({_ChapterKey key, AudioChapterState value});
typedef _AppliedSignature = ({
  _ChapterKey? key,
  AudioChapterState? state,
  Reference? missing,
});

class AudioPlayerViewModel with SubscriptionMixin {
  final isVisible = signal(false);
  final repeatMode = signal(AudioRepeatMode.none);
  final audioSource = signal(const SourceSetting(ot: 'RDB', nt: 'TK'));
  final reference = signal<Reference?>(null);
  final _error = signal<AudioPlaybackError?>(null);
  final _playbackState = signal(AudioPlaybackState.paused);
  late final _speed = signal(player.speed);
  AudioPlaybackError? get error => _error.value;
  AudioPlaybackState get playbackState => _playbackState.value;
  double get speed => _speed.value;
  Future<void> setSpeed(double speed) async {
    if (speed == player.speed) return;
    try {
      await player.setSpeed(speed);
      _speed.value = player.speed;
    } catch (error, stackTrace) {
      _logError('Failed to set speed to $speed', error, stackTrace);
    }
  }

  Testament? get testament {
    final ref = reference.value;
    return ref == null ? null : AudioRepository.testamentForBookId(ref.bookId);
  }

  late final ReadonlySignal<int?> _bookId;
  late final StreamSignal<_SpeakersItem> _speakersAsync;
  late final FlutterComputed<String?> effectiveSource;
  late final ReadonlySignal<_ChapterKey?> _chapterKey;
  late final StreamSignal<_ChapterItem> _chapterAsync;
  late final Stream<
    ({Duration? duration, Duration buffered, Duration position})
  >
  playback;
  final player = AudioPlayer();
  final _bibleNavigation = getIt<BibleNavigation>();
  final _audioRepository = getIt<AudioRepository>();
  Reference? _chapterReference;
  List<AudioTiming> _timings = [];
  AppLocalizations? _localizations;
  final _reloadScope = CancellationScope();
  _AppliedSignature? _handled;
  int _applyVersion = 0;
  int _applyGeneration = 0;
  int _commandGeneration = 0;
  Completer<void>? _pendingReload;
  late final EffectCleanup _disposeGraphEffect;
  void setLocalizations(AppLocalizations localizations) =>
      _localizations = localizations;
  AudioSpeakersState? get _speakersState {
    final async = _speakersAsync.value;
    final bookId = _bookId.value;
    return async.hasValue && async.requireValue.key == bookId
        ? async.requireValue.value
        : null;
  }

  List<Resource> get speakers => _speakersState?.speakers ?? const [];
  AudioPlayerViewModel() {
    playback = combineStreams3(
      player.durationStream,
      player.bufferedPositionStream,
      player.positionStream,
      (duration, buffered, position) =>
          (duration: duration, buffered: buffered, position: position),
    );
    subscribeStream(player.positionStream, _positionStreamHandler);
    subscribeStream(player.playerStateStream, _playerStateStreamHandler);
    subscribeStream(player.errorStream, _errorStreamHandler);
    _bookId = computed(() => isVisible.value ? reference.value?.bookId : null);
    _speakersAsync = streamSignal(() {
      final bookId = _bookId.value;
      if (bookId == null) return const Stream.empty();
      return _keyed(_audioRepository.watchSpeakers(bookId), bookId);
    });
    effectiveSource = computed(() {
      final ref = reference.value;
      final speakers = _speakersState?.speakers;
      if (ref == null || speakers == null || speakers.isEmpty) return null;
      final testament = AudioRepository.testamentForBookId(ref.bookId);
      final selected = audioSource.value.forTestament(testament);
      final keys = speakers.map(_speakerKey);
      return keys.contains(selected) ? selected : keys.first;
    });
    _chapterKey = computed(() {
      final ref = reference.value;
      final source = effectiveSource.value;
      if (!isVisible.value || ref == null || source == null) return null;
      return (source: source, bookId: ref.bookId, chapter: ref.chapter);
    });
    _chapterAsync = streamSignal(() {
      final key = _chapterKey.value;
      if (key == null) return const Stream.empty();
      return _keyed(
        _audioRepository.watchChapter(key.source, key.bookId, key.chapter),
        key,
      );
    });
    _disposeGraphEffect = effect(_onAudioGraphChanged);
  }
  Future<void> changeRepeatMode(AudioRepeatModeType mode) async {
    if (!isVisible.value) return;
    final ref = reference.value;
    repeatMode.value = switch (mode) {
      AudioRepeatModeType.none => AudioRepeatMode.none,
      AudioRepeatModeType.chapter => AudioRepeatMode.chapter,
      AudioRepeatModeType.verse when ref != null => AudioRepeatMode.verse(
        ref.verse,
      ),
      AudioRepeatModeType.verse => repeatMode.value,
    };
  }

  Future<void> changeSource(String source) async {
    if (!isVisible.value) return;
    final testament = this.testament;
    if (testament == null) return;
    await _reload(
      source: audioSource.value.withTestament(testament, source),
      ref: reference.value,
    );
  }

  Future<void> openAt(Reference reference) async {
    isVisible.value = true;
    await jumpTo(reference);
  }

  Future<void> close() async {
    isVisible.value = false;
    await _reset();
  }

  Future<void> _run(String msg, Future<void> Function() fn) async {
    if (!isVisible.value) return;
    try {
      await fn();
    } catch (error, stackTrace) {
      _logError(msg, error, stackTrace);
    }
  }

  Future<void> play() => _run('Failed to play audio', player.play);
  Future<void> pause() => _run('Failed to pause audio', player.pause);
  Future<void> seek(Duration position) =>
      _run('Failed to seek to $position', () => player.seek(position));
  Future<void> jumpTo(Reference reference) async {
    if (!isVisible.value) return;
    await _reload(source: audioSource.value, ref: reference);
  }

  Future<void> jumpToNext() async {
    if (!isVisible.value) return;
    final ref = reference.value;
    if (ref == null) return;
    final next = _resolveNextVerse(ref);
    if (next != null) await jumpTo(next);
  }

  Future<void> jumpToPrev() async {
    if (!isVisible.value) return;
    final ref = reference.value;
    if (ref == null) return;
    final timing = _referenceToTiming(ref);
    if (timing == null) return;
    final shouldRestartVerse =
        (player.position.inMilliseconds / 1000) - timing.start > 1;
    if (shouldRestartVerse) return _seekToReference(ref);
    final prev = _resolvePrevVerse(ref);
    if (prev != null) await jumpTo(prev);
  }

  Future<void> _playerStateStreamHandler(PlayerState state) async {
    try {
      if (state.processingState == ProcessingState.idle) return;
      if (state.processingState != ProcessingState.completed) {
        _playbackState.value = state.processingState != ProcessingState.ready
            ? AudioPlaybackState.loading
            : state.playing
            ? AudioPlaybackState.playing
            : AudioPlaybackState.paused;
        return;
      }
      final ref = reference.value;
      if (ref == null) return;
      switch (repeatMode.value.type) {
        case AudioRepeatModeType.none:
          final next = _resolveNextVerse(ref);
          if (next == null) {
            await player.stop();
            break;
          }
          if (next.bookId == ref.bookId && next.chapter == ref.chapter) {
            await player.pause();
            break;
          }
          await _reload(source: audioSource.value, ref: next);
        case AudioRepeatModeType.chapter:
          await _seekToReference(_ref(ref.bookId, ref.chapter, 1));
        default:
          break;
      }
    } on CancelledError {
      return;
    } catch (error, stackTrace) {
      _logError('Failed to handle audio state: $state', error, stackTrace);
    }
  }

  Future<void> _errorStreamHandler(Object error) async {
    if (error is PlayerException && error.code == 10000000) {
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
      if (_chapterReference == null || position == null) return;
      final mapped = _positionToReference(position);
      if (mapped == null) return;
      final target = reference.value;
      if (target != null &&
          (mapped.bookId != target.bookId ||
              mapped.chapter != target.chapter)) {
        return;
      }
      reference.value = mapped;
      if (repeatMode.value.type != AudioRepeatModeType.verse) return;
      final targetVerse = repeatMode.value.target;
      if (targetVerse == null) return;
      final targetRef = _ref(mapped.bookId, mapped.chapter, targetVerse);
      final timing = _referenceToTiming(targetRef);
      if (timing == null) return;
      final beforeStart = position.inMilliseconds < timing.start * 1000;
      final pastEnd = position.inMilliseconds - (timing.end * 1000) >= -1;
      if (!beforeStart && !pastEnd) return;
      await _seekToReference(targetRef);
    } catch (error, stackTrace) {
      _logError('Failed to handle audio position', error, stackTrace);
    }
  }

  Future<void> _reset({Reference? reference, AudioPlaybackError? error}) async {
    try {
      await player.clearAudioSources();
    } catch (e, stackTrace) {
      _logError('Failed to clear audio sources', e, stackTrace);
    }
    this.reference.value = reference;
    _error.value = error;
    _playbackState.value = AudioPlaybackState.paused;
    _timings = [];
    _chapterReference = null;
  }

  Future<void> _resetMissing(Reference ref) =>
      _reset(reference: ref, error: AudioFileMissingError(ref));
  void _onAudioGraphChanged() {
    final ref = reference.value;
    if (!isVisible.value || ref == null) {
      _handled = null;
      _applyGeneration++;
      _reloadScope.cancelAll();
      _completePendingReload();
      return;
    }
    final speakersAsync = _speakersAsync.value;
    if (speakersAsync.hasError) {
      _logAsyncError('Speakers watch failed', speakersAsync);
      _handleMissing(ref);
      return;
    }
    if (!speakersAsync.hasValue) return _cancelForNewKey(_chapterKey.value);
    final speakers = speakersAsync.requireValue;
    if (speakers.key != _bookId.value) return;
    if (speakers.value.speakers.isEmpty) return _handleMissing(ref);
    final key = _chapterKey.value;
    if (key == null) return;
    final chapterAsync = _chapterAsync.value;
    if (chapterAsync.hasError) {
      _logAsyncError('Chapter watch failed for $key', chapterAsync);
      return _handleChapter(key, const AudioChapterUnavailable(), ref);
    }
    if (!chapterAsync.hasValue) return _cancelForNewKey(key);
    final chapter = chapterAsync.requireValue;
    if (chapter.key != key) return _cancelForNewKey(key);
    _handleChapter(key, chapter.value, ref);
  }

  void _handleChapter(_ChapterKey key, AudioChapterState state, Reference ref) {
    final target = ref.bookId == key.bookId && ref.chapter == key.chapter
        ? ref
        : _ref(key.bookId, key.chapter, 1);
    _handle((key: key, state: state, missing: null), target, state);
  }

  void _handleMissing(Reference ref) =>
      _handle((key: null, state: null, missing: ref), ref, null);
  void _handle(
    _AppliedSignature signature,
    Reference target,
    AudioChapterState? state,
  ) {
    if (signature == _handled) return _completePendingReload();
    _handled = signature;
    _applyVersion++;
    unawaited(_apply(target, state, ++_applyGeneration));
  }

  Future<void> _apply(
    Reference target,
    AudioChapterState? state,
    int generation,
  ) async {
    try {
      await _reloadScope.run((guard) async {
        if (state == null) {
          await guard(
            _reset(reference: target, error: AudioFileMissingError(target)),
          );
        } else {
          await guard(_applyChapterState(state, target, guard));
        }
      });
      if (generation == _applyGeneration) _completePendingReload();
    } on CancelledError {
      return;
    } catch (error, stackTrace) {
      if (generation != _applyGeneration) return;
      _logError('Failed to apply audio chapter state', error, stackTrace);
      _completePendingReload();
    }
  }

  void _cancelForNewKey(_ChapterKey? key) {
    if (_handled == null || _handled!.key == key) return;
    _handled = null;
    _applyGeneration++;
    _reloadScope.cancelAll();
  }

  void _completePendingReload() {
    final pending = _pendingReload;
    _pendingReload = null;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  Future<void> _reload({
    required SourceSetting source,
    required Reference? ref,
  }) async {
    if (repeatMode.value.type == AudioRepeatModeType.verse) {
      repeatMode.value = ref == null
          ? AudioRepeatMode.none
          : AudioRepeatMode.verse(ref.verse);
    }
    if (ref == null) {
      audioSource.value = source;
      reference.value = null;
      _reloadScope.cancelAll();
      await _reset();
      return;
    }
    final previous = _pendingReload;
    if (previous != null && !previous.isCompleted) previous.complete();
    final generation = ++_commandGeneration;
    final waiter = Completer<void>();
    _pendingReload = waiter;
    final appliedVersion = _applyVersion;
    audioSource.value = source;
    reference.value = ref;
    await waiter.future;
    if (generation != _commandGeneration) return;
    if (_applyVersion == appliedVersion) {
      if (_error.value is AudioFileMissingError) {
        _error.value = AudioFileMissingError(ref);
      }
      await _seekToReference(ref);
      reference.value = ref;
    }
  }

  Future<void> _applyChapterState(
    AudioChapterState state,
    Reference target,
    Guard guard,
  ) async {
    if (state case AudioChapterUnavailable()) {
      await guard(_resetMissing(target));
      return;
    }
    final available = state as AudioChapterAvailable;
    final audioUrl = available.audioUrl;
    final timings = available.timings;
    _error.value = null;
    _timings = timings;
    _chapterReference = _ref(target.bookId, target.chapter, 1);
    final l = _localizations;
    final title = l == null
        ? "Bible"
        : "${bookNameFromLocalizations(l, target.bookId)} ${target.chapter}";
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
      _logError('Failed to load audio from $audioUrl', error, stackTrace);
      await guard(_reset(reference: target, error: AudioUnknownError(target)));
      return;
    }
    await guard(_seekToReference(target));
    reference.value = target;
    if (!wasPlaying) return;
    try {
      await guard(player.play());
    } on CancelledError {
      rethrow;
    } catch (error, stackTrace) {
      _logError('Failed to resume audio after $audioUrl', error, stackTrace);
    }
  }

  AudioTiming? _referenceToTiming(Reference reference) {
    if (reference.verse < 1 || reference.verse > _timings.length) return null;
    for (final timing in _timings) {
      if (timing.verseNumber == reference.verse) return timing;
    }
    return null;
  }

  Future<void> _seekToReference(Reference reference) async {
    final timing = _referenceToTiming(reference);
    if (timing == null) return;
    try {
      await player.seek(Duration(milliseconds: (timing.start * 1000).toInt()));
    } catch (error, stackTrace) {
      _logError('Failed to seek audio to $reference', error, stackTrace);
    }
  }

  Reference? _resolveNextVerse(Reference c) {
    final count = _bibleNavigation.getVerseCount(c.bookId, c.chapter);
    if (c.verse < count) return _ref(c.bookId, c.chapter, c.verse + 1);
    final next = _bibleNavigation.getNextChapter(
      ChapterIdentifier(c.bookId, c.chapter),
    );
    return next == null ? null : _ref(next.bookId, next.chapter, 1);
  }

  Reference? _resolvePrevVerse(Reference c) {
    if (c.verse > 1) return _ref(c.bookId, c.chapter, c.verse - 1);
    final prev = _bibleNavigation.getPreviousChapter(
      ChapterIdentifier(c.bookId, c.chapter),
    );
    if (prev == null) return null;
    final verse = _bibleNavigation.getVerseCount(prev.bookId, prev.chapter);
    return _ref(prev.bookId, prev.chapter, verse);
  }

  Reference? _positionToReference(Duration position) {
    final chapter = _chapterReference;
    if (chapter == null) return null;
    for (final timing in _timings.reversed) {
      if (timing.start * 1000 <= position.inMilliseconds) {
        return _ref(chapter.bookId, chapter.chapter, timing.verseNumber);
      }
    }
    return null;
  }

  Future<void> dispose() async {
    _disposeGraphEffect();
    _reloadScope.cancelAll();
    _applyGeneration++;
    _commandGeneration++;
    _completePendingReload();
    disposeSubscriptions();
    for (final s in <ReadonlySignal<dynamic>>[
      _speakersAsync,
      _chapterAsync,
      isVisible,
      repeatMode,
      audioSource,
      reference,
      _error,
      _playbackState,
    ]) {
      s.dispose();
    }
    try {
      await player.dispose();
    } catch (error, stackTrace) {
      _logError('Error disposing audio player view model', error, stackTrace);
    }
  }
}

Stream<({K key, T value})> _keyed<K, T>(Stream<T> source, K key) =>
    source.map((value) => (key: key, value: value));
void _logError(String message, Object error, StackTrace? stackTrace) =>
    log.error(message, error: error, stackTrace: stackTrace);
void _logAsyncError(String message, AsyncState<dynamic> state) =>
    _logError(message, state.error!, state.stackTrace);
String _speakerKey(Resource speaker) =>
    speaker.id.substring(speaker.id.indexOf('/') + 1);
Reference _ref(int bookId, int chapter, int verse) =>
    Reference(bookId: bookId, chapter: chapter, verse: verse);
