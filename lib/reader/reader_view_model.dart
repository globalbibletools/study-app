import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/cancellation.dart';
import 'package:gbt/audio/audio_player_view_model.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/bible_window_view_model.dart';
import 'package:gbt/reader/hebrew_greek_window_view_model.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/scroll_sync_model.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';

export 'package:gbt/reader/scroll_sync_model.dart';

enum ReaderKind { root, preview }

const double _syncTolerance = 0.005;
const Duration _scrollPersistDebounce = Duration(milliseconds: 400);

class ReaderViewModel extends ChangeNotifier implements ReaderScrollSync {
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
       _resourceService = settings == null ? null : getIt<ResourceService>(),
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
    _resourceService?.addResourceChangeListener(
      ResourceType.bible,
      _onBibleResourceChanged,
    );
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
    _session?.attachNavigationTarget(navigateTo);
    _loadBibleTextDirection();
  }

  final ReaderKind kind;
  final SettingsRepository? _settings;
  final _readerSettings = getIt<ReaderSettingsViewModel>();
  final ReadingSessionViewModel? _session;
  final ResourceService? _resourceService;
  late final ValueListenable<String> _currentBibleListenable;
  final AudioPlayerViewModel audioPlayerViewModel;
  AudioPlayerViewModel get audio => audioPlayerViewModel;

  ReadingSessionViewModel? get session => _session;

  final ValueNotifier<Reference> anchor;

  String _currentBible;
  String get currentBible => _currentBible;

  ResourceLanguageTextDirection _bibleTextDirection =
      ResourceLanguageTextDirection.ltr;
  ResourceLanguageTextDirection get bibleTextDirection => _bibleTextDirection;
  int _bibleLanguageToken = 0;

  void _loadBibleTextDirection() {
    final resourceService = _resourceService ?? getIt<ResourceService>();
    final token = ++_bibleLanguageToken;
    unawaited(
      resourceService
          .getLanguageForResource(ResourceType.bible, _currentBible)
          .then<void>((language) {
            if (token != _bibleLanguageToken) return;
            final direction =
                language?.textDirection ?? ResourceLanguageTextDirection.ltr;
            if (direction == _bibleTextDirection) return;
            _bibleTextDirection = direction;
            notifyListeners();
          })
          .catchError((_) {}),
    );
  }

  void _onCurrentBibleChanged() {
    final bibleId = _currentBibleListenable.value;
    if (bibleId == _currentBible) return;
    _currentBible = bibleId;
    _disposeBibleWindow();
    _loadBibleTextDirection();
    notifyListeners();
  }

  void reloadChaptersForBible(String bibleId) {
    if (bibleId != _currentBible) return;
    _disposeBibleWindow();
    notifyListeners();
  }

  Future<void> _onBibleResourceChanged(
    ResourceType type,
    String bibleId,
  ) async {
    if (bibleId != _currentBible) return;

    final settings = _settings;
    final resourceService = _resourceService;
    if (settings == null || resourceService == null) return;

    if (!await resourceService.resourceExists(ResourceType.bible, bibleId)) {
      final previous = settings.currentBible.value;
      await settings.currentBible.clear();
      if (settings.currentBible.value != previous) return;
    }

    reloadChaptersForBible(bibleId);
  }

  BibleWindowViewModel? _bibleWindow;

  void _disposeBibleWindow() {
    _bibleWindow?.dispose();
    _bibleWindow = null;
  }

  Reference _windowInitialReference() =>
      _chapterOf(_position) ?? _displayReference ?? anchor.value;

  BibleWindowViewModel get bibleWindow {
    final existing = _bibleWindow;
    if (existing != null) return existing;
    final window = BibleWindowViewModel(
      bibleId: _currentBible,
      initialReference: _windowInitialReference(),
      onAcquisitionUnavailable: () =>
          _readerSettings.setParallelBibleEnabled(false),
    );
    _bibleWindow = window;
    return window;
  }

  HebrewGreekWindowViewModel? _hebrewGreekWindow;

  HebrewGreekWindowViewModel get hebrewGreekWindow {
    final existing = _hebrewGreekWindow;
    if (existing != null) return existing;
    final window = HebrewGreekWindowViewModel(
      initialReference: _windowInitialReference(),
    );
    _hebrewGreekWindow = window;
    return window;
  }

  Object? _activeSource;
  @override
  bool isSourceActive(Object source) => _activeSource == source;
  @override
  void setActiveSource(Object source) {
    _activeSource = source;
  }

  @override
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

  final ValueNotifier<ReaderPositionUpdate?> _positionNotifier = ValueNotifier(
    null,
  );

  /// Position changes at scroll frequency. The reader notifier itself stays
  /// silent for these; it only fires for structural changes (bible switch,
  /// window recreation, settings).
  @override
  ValueListenable<ReaderPositionUpdate?> get positionListenable =>
      _positionNotifier;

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

  @override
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
      _bibleWindow?.ensure(scrollReference);
      _hebrewGreekWindow?.ensure(scrollReference);
    }

    _positionNotifier.value = ReaderPositionUpdate(
      position: position,
      displayReference: displayReference,
      animated: animated,
      isSeek: isSeek,
    );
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
    _bibleLanguageToken++;
    _readerSettings.removeListener(_onReaderSettingsChanged);
    _resourceService?.removeResourceChangeListener(
      ResourceType.bible,
      _onBibleResourceChanged,
    );
    _currentBibleListenable.removeListener(_onCurrentBibleChanged);
    _session?.attachNavigationTarget(null);
    _flashTimer?.cancel();
    _flashTimer = null;
    _wordFlashTimer?.cancel();
    _wordFlashTimer = null;
    _disposeBibleWindow();
    _hebrewGreekWindow?.dispose();
    _hebrewGreekWindow = null;
    audioPlayerViewModel.reference.removeListener(_onAudioReferenceChanged);
    audioPlayerViewModel.dispose();
    _flashedReference.dispose();
    _flashedWordId.dispose();
    _positionNotifier.dispose();
    anchor.dispose();
    super.dispose();
  }
}
