import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/cancellation.dart';
import 'package:gbt/audio/audio_player_view_model.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/reader_chapter_view_model.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';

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
    required UserSettings settings,
    required ReadingSessionViewModel session,
    ReaderSettingsViewModel? readerSettings,
  }) : this._(
         settings: settings,
         session: session,
         readerSettings: readerSettings ?? _registeredReaderSettings(),
         initialReference: settings.currentReference,
         kind: ReaderKind.root,
       );

  ReaderViewModel.ephemeral({
    required Reference initialReference,
    ReaderSettingsViewModel? readerSettings,
  }) : this._(
         settings: null,
         session: null,
         readerSettings: readerSettings ?? _registeredReaderSettings(),
         initialReference: initialReference,
         kind: ReaderKind.preview,
       );

  static ReaderSettingsViewModel? _registeredReaderSettings() {
    if (!getIt.isRegistered<ReaderSettingsViewModel>()) return null;
    return getIt<ReaderSettingsViewModel>();
  }

  ReaderViewModel._({
    required UserSettings? settings,
    required ReadingSessionViewModel? session,
    required ReaderSettingsViewModel? readerSettings,
    required Reference initialReference,
    required this.kind,
  }) : _settings = settings,
       _session = session,
       _readerSettings = readerSettings,
       _bibleService = settings == null ? null : getIt<BibleService>(),
       _currentBible =
           settings?.currentBible ?? getIt<UserSettings>().currentBible,
       audioPlayerViewModel = AudioPlayerViewModel(),
       anchor = ValueNotifier(initialReference) {
    final ref = anchor.value;
    if (settings != null) _lastSavedReference = ref;

    final settingsChanges = settings?.changes ?? getIt<UserSettings>().changes;
    _settingsSubscription = settingsChanges.listen(_onSettingsChanged);
    _bibleService?.addBibleResourceChangeListener(_onBibleResourceChanged);
    _parallelBibleEnabled = readerSettings?.parallelBibleEnabled ?? false;
    readerSettings?.addListener(_onReaderSettingsChanged);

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
  final UserSettings? _settings;
  final ReaderSettingsViewModel? _readerSettings;
  final ReadingSessionViewModel? _session;
  final BibleService? _bibleService;
  StreamSubscription<SettingsChange>? _settingsSubscription;
  final AudioPlayerViewModel audioPlayerViewModel;
  AudioPlayerViewModel get audio => audioPlayerViewModel;

  ReadingSessionViewModel? get session => _session;

  final ValueNotifier<Reference> anchor;

  String _currentBible;
  String get currentBible => _currentBible;

  void _onSettingsChanged(SettingsChange change) {
    if (change.key != UserSettings.currentBibleKey) return;
    final bibleId = change.value;
    if (bibleId is! String || bibleId == _currentBible) return;
    _currentBible = bibleId;
    for (final viewModel in _chapterViewModels.values) {
      viewModel.invalidateTranslation();
    }
    notifyListeners();
  }

  void reloadChaptersForBible(String bibleId) {
    if (bibleId != _currentBible) return;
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
      final previous = settings.currentBible;
      await settings.clearCurrentBible();
      if (settings.currentBible != previous) return;
    }

    reloadChaptersForBible(bibleId);
  }

  final Map<(int, int), ReaderChapterViewModel> _chapterViewModels = {};

  ReaderChapterViewModel chapterViewModel(int bookId, int chapter) {
    final key = (bookId, chapter);
    final existing = _chapterViewModels[key];
    if (existing != null) return existing;
    final viewModel = ReaderChapterViewModel(
      onTranslationUnavailable: closeBiblePanel,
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

  bool _isSinglePanel = true;
  bool _parallelBibleEnabled = false;
  bool get isSinglePanel => _readerSettings == null
      ? _isSinglePanel
      : !_readerSettings.parallelBibleEnabled;

  void _onReaderSettingsChanged() {
    final enabled = _readerSettings?.parallelBibleEnabled ?? false;
    if (enabled == _parallelBibleEnabled) return;
    _parallelBibleEnabled = enabled;
    reanchorToCurrentReference();
    notifyListeners();
  }

  void togglePanelState() {
    final readerSettings = _readerSettings;
    if (readerSettings != null) {
      readerSettings.toggleParallelBible();
      return;
    }
    reanchorToCurrentReference();
    _isSinglePanel = !_isSinglePanel;
    notifyListeners();
  }

  void closeBiblePanel() {
    if (isSinglePanel) return;
    final readerSettings = _readerSettings;
    if (readerSettings != null) {
      readerSettings.setParallelBibleEnabled(false);
      return;
    }
    _isSinglePanel = true;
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
    await settings.setCurrentReference(ref);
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
    _readerSettings?.removeListener(_onReaderSettingsChanged);
    _bibleService?.removeBibleResourceChangeListener(_onBibleResourceChanged);
    _settingsSubscription?.cancel();
    _settingsSubscription = null;
    _session?.attachNavigationTarget(null);
    _flashTimer?.cancel();
    _flashTimer = null;
    _wordFlashTimer?.cancel();
    _wordFlashTimer = null;
    anchor.removeListener(_onAnchorChanged);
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
