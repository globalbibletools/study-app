import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/cancellation.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/audio/audio_player_view_model.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/bible_window_view_model.dart';
import 'package:gbt/reader/hebrew_greek_window_view_model.dart';
import 'package:gbt/reader/reader_chapter_view_model.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';

enum ReaderKind { root, preview }

enum AnchorEnd { start, end }

@immutable
class Anchor {
  const Anchor(this.ref, this.end);

  const Anchor.top() : ref = null, end = AnchorEnd.start;
  const Anchor.bottom() : ref = null, end = AnchorEnd.end;

  final Reference? ref;
  final AnchorEnd end;

  bool get isTop => ref == null && end == AnchorEnd.start;
  bool get isBottom => ref == null && end == AnchorEnd.end;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Anchor &&
          runtimeType == other.runtimeType &&
          ref == other.ref &&
          end == other.end;

  @override
  int get hashCode => Object.hash(ref, end);

  @override
  String toString() {
    if (ref == null) return isTop ? 'Anchor.top' : 'Anchor.bottom';
    return 'Anchor(${ref!.bookId}:${ref!.chapter}:${ref!.verse}, $end)';
  }
}

@immutable
class SyncPosition {
  SyncPosition(this.from, this.to, double t) : t = t.clamp(0.0, 1.0);

  final Anchor from;
  final Anchor to;
  final double t;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SyncPosition &&
          runtimeType == other.runtimeType &&
          from == other.from &&
          to == other.to &&
          t == other.t;

  @override
  int get hashCode => Object.hash(from, to, t);

  @override
  String toString() => 'SyncPosition($from -> $to @ ${t.toStringAsFixed(4)})';
}

const double _syncTolerance = 0.005;
const Duration _scrollPersistDebounce = Duration(milliseconds: 400);

class ReaderViewModel extends ChangeNotifier {
  ReaderViewModel.root({
    required SettingsRepository settings,
    required ReadingSessionViewModel session,
  }) : this._(
         settings: settings,
         session: session,
         initialReference: settings.currentReference.value,
         kind: ReaderKind.root,
       );

  ReaderViewModel.ephemeral({required Reference initialReference})
    : this._(
        settings: null,
        session: null,
        initialReference: initialReference,
        kind: ReaderKind.preview,
      );

  ReaderViewModel._({
    required SettingsRepository? settings,
    required ReadingSessionViewModel? session,
    required Reference initialReference,
    required this.kind,
  }) : _settings = settings,
       _session = session,
       _bibleService = settings == null ? null : getIt<BibleService>(),
       _currentBible =
           settings?.currentBible.value ??
           getIt<SettingsRepository>().currentBible.value,
       audioPlayerViewModel = AudioPlayerViewModel(),
       anchor = ValueNotifier(initialReference) {
    final ref = anchor.value;
    if (settings != null) _lastSavedReference = ref;

    _currentBibleListenable =
        settings?.currentBible ?? getIt<SettingsRepository>().currentBible;
    _currentBibleListenable.addListener(_onCurrentBibleChanged);
    _bibleService?.addBibleResourceChangeListener(_onBibleResourceChanged);
    _parallelBibleEnabled = _readerSettings.parallelBibleEnabled;
    _readerSettings.addListener(_onReaderSettingsChanged);

    final top = Anchor(ref, AnchorEnd.start);
    _applyPosition(
      'manager',
      SyncPosition(top, top, 0.0),
      displayReference: ref,
      animated: false,
      isSeek: true,
    );

    audioPlayerViewModel.reference.addListener(_onAudioReferenceChanged);
    anchor.addListener(_onAnchorChanged);
    _session?.attachNavigationTarget(navigateTo);
  }

  final ReaderKind kind;
  final SettingsRepository? _settings;
  final _readerSettings = getIt<ReaderSettingsViewModel>();
  final ReadingSessionViewModel? _session;
  final BibleService? _bibleService;
  late final ValueListenable<String> _currentBibleListenable;
  final AudioPlayerViewModel audioPlayerViewModel;
  AudioPlayerViewModel get audio => audioPlayerViewModel;

  ReadingSessionViewModel? get session => _session;

  final ValueNotifier<Reference> anchor;

  String _currentBible;
  String get currentBible => _currentBible;

  void _onCurrentBibleChanged() {
    final bibleId = _currentBibleListenable.value;
    if (bibleId == _currentBible) return;
    _currentBible = bibleId;
    for (final viewModel in _chapterViewModels.values) {
      viewModel.invalidateTranslation();
    }
    notifyListeners();
  }

  void reloadChaptersForBible(String bibleId) {
    if (bibleId != _currentBible) return;
    _bibleWindow?.reload();
    var invalidated = false;
    for (final viewModel in _chapterViewModels.values) {
      if (viewModel.invalidateTranslation(bibleId: bibleId)) {
        invalidated = true;
      }
    }
    if (invalidated) notifyListeners();
  }

  Future<void> _onBibleResourceChanged(String bibleId) async {
    if (bibleId != _currentBible) return;

    final settings = _settings;
    final bibleService = _bibleService;
    if (settings == null || bibleService == null) return;

    if (!await bibleService.bibleExists(bibleId)) {
      final previous = settings.currentBible.value;
      await settings.currentBible.clear();
      if (settings.currentBible.value != previous) return;
    }

    reloadChaptersForBible(bibleId);
  }

  BibleWindowViewModel? _bibleWindow;

  Reference _windowInitialReference() =>
      _chapterOf(_position) ?? _displayReference ?? anchor.value;

  BibleWindowViewModel get bibleWindow {
    final existing = _bibleWindow;
    if (existing != null) return existing;
    final window = BibleWindowViewModel(
      bibleService: _bibleService ?? getIt<BibleService>(),
      bibleNavigation: getIt<BibleNavigation>(),
      currentBible: _currentBibleListenable,
      initialReference: _windowInitialReference(),
      initialFraction: _position?.t ?? 0,
    );
    _bibleWindow = window;
    return window;
  }

  HebrewGreekWindowViewModel? _hebrewGreekWindow;

  HebrewGreekWindowViewModel get hebrewGreekWindow {
    final existing = _hebrewGreekWindow;
    if (existing != null) return existing;
    final window = HebrewGreekWindowViewModel(
      database: getIt<HebrewGreekDatabase>(),
      bibleNavigation: getIt<BibleNavigation>(),
      initialReference: _windowInitialReference(),
      initialFraction: _position?.t ?? 0,
    );
    _hebrewGreekWindow = window;
    return window;
  }

  final Map<(int, int), ReaderChapterViewModel> _chapterViewModels = {};

  ReaderChapterViewModel chapterViewModel(int bookId, int chapter) {
    final key = (bookId, chapter);
    final existing = _chapterViewModels[key];
    if (existing != null) return existing;
    final viewModel = ReaderChapterViewModel(
      onTranslationUnavailable: () =>
          _readerSettings.setParallelBibleEnabled(false),
    );
    _chapterViewModels[key] = viewModel;
    return viewModel;
  }

  void _onAnchorChanged() {
    final ref = anchor.value;
    final stale = <ReaderChapterViewModel>[];
    _chapterViewModels.removeWhere((key, viewModel) {
      final keep = key.$1 == ref.bookId && (key.$2 - ref.chapter).abs() <= 1;
      if (!keep) stale.add(viewModel);
      return !keep;
    });
    for (final viewModel in stale) {
      viewModel.dispose();
    }
  }

  Object? _activeSource;
  bool isSourceActive(Object source) => _activeSource == source;
  void setActiveSource(Object source) {
    _activeSource = source;
  }

  void clearActiveSource() {
    _activeSource = null;
  }

  SyncPosition? _position;
  SyncPosition? get position => _position;

  Reference? _displayReference;
  Reference? get displayReference => _displayReference;

  Reference? get currentReference => _displayReference ?? _chapterOf(_position);

  Reference? _lastSavedReference;

  Timer? _scrollPersistTimer;

  bool _lastUpdateAnimated = false;

  bool get lastUpdateAnimated => _lastUpdateAnimated;

  bool _lastUpdateIsSeek = false;

  bool get lastUpdateIsSeek => _lastUpdateIsSeek;

  bool _parallelBibleEnabled = false;
  bool get isSinglePanel => !_readerSettings.parallelBibleEnabled;

  void _onReaderSettingsChanged() {
    final enabled = _readerSettings.parallelBibleEnabled;
    if (enabled == _parallelBibleEnabled) return;
    _parallelBibleEnabled = enabled;
    reanchorToCurrentReference();
    notifyListeners();
  }

  void navigateTo(Reference ref, {bool animated = false}) {
    clearActiveSource();
    _writeChapterAnchor(ref);
    _seek(ref, animated: animated);
    _flushCurrentReferencePersist();
    audioPlayerViewModel.pause();
    audioPlayerViewModel.jumpTo(ref);
  }

  Future<void> toggleAudio() async {
    if (audioPlayerViewModel.isVisible) {
      await audioPlayerViewModel.close();
      return;
    }

    final ref = currentReference;
    if (ref == null) return;

    try {
      await audioPlayerViewModel.openAt(ref);
    } on CancelledError {
      return;
    }

    await audioPlayerViewModel.play();
  }

  Future<void> onCovered() => audioPlayerViewModel.pause();

  void seekTo(Reference ref, {bool animated = false}) {
    clearActiveSource();
    _persistSeek(ref, animated: animated);
  }

  final ValueNotifier<Reference?> _flashedReference = ValueNotifier(null);

  /// A verse to highlight transiently, independent of the audio position.
  ValueListenable<Reference?> get flashedReference => _flashedReference;

  Timer? _flashTimer;

  /// Highlights [ref] briefly without changing navigation or audio state.
  ///
  /// Repeated calls replace the prior flash and restart the timer.
  void flashVerse(
    Reference ref, {
    Duration duration = const Duration(milliseconds: 1500),
  }) {
    _flashTimer?.cancel();
    _flashedReference.value = ref;
    _flashTimer = Timer(duration, () {
      _flashedReference.value = null;
      _flashTimer = null;
    });
  }

  final ValueNotifier<String?> _flashedWordId = ValueNotifier(null);

  ValueListenable<String?> get flashedWordId => _flashedWordId;

  Timer? _wordFlashTimer;

  void flashWord(String wordId) {
    _wordFlashTimer?.cancel();
    _flashedWordId.value = wordId;
    _wordFlashTimer = Timer(const Duration(milliseconds: 1500), () {
      _flashedWordId.value = null;
      _wordFlashTimer = null;
    });
  }

  void _persistSeek(Reference ref, {required bool animated}) {
    _seek(ref, animated: animated);
    _flushCurrentReferencePersist();
  }

  bool _seek(Reference ref, {required bool animated}) {
    final anchor = Anchor(ref, AnchorEnd.start);
    return _applyPosition(
      'manager',
      SyncPosition(anchor, anchor, 0.0),
      displayReference: ref,
      animated: animated,
      isSeek: true,
    );
  }

  void reportPosition(
    Object panelId,
    SyncPosition position, {
    Reference? display,
  }) {
    final changed = _applyPosition(
      panelId,
      position,
      displayReference: display,
      animated: false,
      isSeek: false,
    );
    if (changed) _scheduleCurrentReferencePersist();
  }

  void reanchorToCurrentReference() {
    final ref = currentReference;
    if (ref != null) _writeChapterAnchor(ref);
  }

  Future<void> persistCurrentChapter() {
    _scrollPersistTimer?.cancel();
    _scrollPersistTimer = null;
    return _persistCurrentReference();
  }

  void _writeChapterAnchor(Reference ref) {
    final current = anchor.value;
    if (current.bookId == ref.bookId && current.chapter == ref.chapter) {
      return;
    }
    anchor.value = Reference(
      bookId: ref.bookId,
      chapter: ref.chapter,
      verse: 1,
    );
  }

  bool _applyPosition(
    Object source,
    SyncPosition position, {
    required Reference? displayReference,
    required bool animated,
    required bool isSeek,
  }) {
    if (_activeSource != null && _activeSource != source) return false;

    _lastUpdateAnimated = animated;
    _lastUpdateIsSeek = isSeek;

    if (_position != null &&
        _position!.from == position.from &&
        _position!.to == position.to &&
        _displayReference == displayReference &&
        (position.t - _position!.t).abs() < _syncTolerance) {
      return false;
    }

    _position = position;
    _displayReference = displayReference;

    final scrollReference = _chapterOf(position) ?? displayReference;
    if (scrollReference != null) {
      _bibleWindow?.updateScrollState(scrollReference, fraction: position.t);
      _hebrewGreekWindow?.updateScrollState(
        scrollReference,
        fraction: position.t,
      );
    }

    notifyListeners();
    return true;
  }

  void _scheduleCurrentReferencePersist() {
    if (_settings == null) return;
    _scrollPersistTimer?.cancel();
    _scrollPersistTimer = Timer(_scrollPersistDebounce, () {
      _scrollPersistTimer = null;
      unawaited(_persistCurrentReference());
    });
  }

  void _flushCurrentReferencePersist() {
    _scrollPersistTimer?.cancel();
    _scrollPersistTimer = null;
    if (_settings == null) return;
    unawaited(_persistCurrentReference());
  }

  Future<void> _persistCurrentReference() {
    if (_settings == null) return Future.value();
    final ref = currentReference;
    if (ref == null) return Future.value();
    return _persistReference(ref);
  }

  Future<void> _persistReference(Reference ref) async {
    final settings = _settings;
    if (settings == null) return;
    final last = _lastSavedReference;
    if (last != null &&
        last.bookId == ref.bookId &&
        last.chapter == ref.chapter &&
        last.verse == ref.verse) {
      return;
    }
    _lastSavedReference = ref;
    await settings.currentReference.set(ref);
  }

  Reference? _chapterOf(SyncPosition? position) {
    if (position == null) return null;

    final from = position.from.ref;
    final to = position.to.ref;
    if (from == null && to == null) return null;

    if (from != null && to != null) {
      if (from.bookId == to.bookId && from.chapter == to.chapter) return from;
      return position.t < 0.5 ? from : to;
    }

    return from ?? to;
  }

  void _onAudioReferenceChanged() {
    if (_activeSource != null) return;

    final reference = audioPlayerViewModel.reference.value;
    if (reference == null) return;

    _persistSeek(reference, animated: true);
  }

  @override
  void dispose() {
    _flushCurrentReferencePersist();
    _readerSettings.removeListener(_onReaderSettingsChanged);
    _bibleService?.removeBibleResourceChangeListener(_onBibleResourceChanged);
    _currentBibleListenable.removeListener(_onCurrentBibleChanged);
    _session?.attachNavigationTarget(null);
    _flashTimer?.cancel();
    _flashTimer = null;
    _wordFlashTimer?.cancel();
    _wordFlashTimer = null;
    anchor.removeListener(_onAnchorChanged);
    _bibleWindow?.dispose();
    _bibleWindow = null;
    _hebrewGreekWindow?.dispose();
    _hebrewGreekWindow = null;
    for (final viewModel in _chapterViewModels.values) {
      viewModel.dispose();
    }
    _chapterViewModels.clear();
    audioPlayerViewModel.reference.removeListener(_onAudioReferenceChanged);
    audioPlayerViewModel.dispose();
    _flashedReference.dispose();
    _flashedWordId.dispose();
    anchor.dispose();
    super.dispose();
  }
}
