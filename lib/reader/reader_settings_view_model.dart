import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/resources/resource_service.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';

typedef _SettingsSnapshot = ({
  double hebrewFontScale,
  double greekFontScale,
  double bibleFontScale,
  double wordDetailsFontScale,
  VerseLayout verseLayout,
  String currentBible,
  String glossLang,
});

class ReaderSettingsViewModel extends ChangeNotifier {
  final _settings = getIt<SettingsRepository>();
  late final _resources = getIt<ResourceService>();
  final _commands = SerialQueue();

  ReaderSettingsViewModel() {
    _snapshot = _readSnapshot();
    _settingListenables = [
      _settings.hebrewFontScale,
      _settings.greekFontScale,
      _settings.bibleFontScale,
      _settings.wordDetailsFontScale,
      _settings.verseLayout,
      _settings.currentBible,
      _settings.glossLang,
    ];
    for (final listenable in _settingListenables) {
      listenable.addListener(_onSettingChanged);
    }
  }

  late final List<Listenable> _settingListenables;
  late _SettingsSnapshot _snapshot;

  double get hebrewFontScale => _settings.hebrewFontScale.value;

  double get greekFontScale => _settings.greekFontScale.value;

  double get bibleFontScale => _settings.bibleFontScale.value;

  double get lexiconFontScale => _settings.wordDetailsFontScale.value;

  double get wordDetailsFontScale => _settings.wordDetailsFontScale.value;

  VerseLayout get verseLayout => _settings.verseLayout.value;

  String get currentBible => _settings.currentBible.value;

  String get glossLang => _settings.glossLang.value;

  bool _parallelBibleEnabled = false;
  bool get parallelBibleEnabled => _parallelBibleEnabled;

  double get baseFontSize => SettingsRepository.baseFontSize;

  List<Resource> _bibleResources = const [];
  List<Resource> get bibleResources => UnmodifiableListView(_bibleResources);

  List<Resource> _glossResources = const [];
  List<Resource> get glossResources => UnmodifiableListView(_glossResources);

  String? get currentBibleName =>
      _resourceNameFor(_bibleResources, currentBible);

  String? get currentGlossLanguageName =>
      _resourceNameFor(_glossResources, glossLang);

  static String? _resourceNameFor(List<Resource> resources, String id) {
    for (final resource in resources) {
      if (resource.id == id) return resource.resourceName;
    }
    return null;
  }

  static bool isHebrew(int bookId) => bookId <= 39;

  _SettingsSnapshot _readSnapshot() => (
    hebrewFontScale: _settings.hebrewFontScale.value,
    greekFontScale: _settings.greekFontScale.value,
    bibleFontScale: _settings.bibleFontScale.value,
    wordDetailsFontScale: _settings.wordDetailsFontScale.value,
    verseLayout: _settings.verseLayout.value,
    currentBible: _settings.currentBible.value,
    glossLang: _settings.glossLang.value,
  );

  Future<void> refreshResources() =>
      _commands.runCoalesced('refresh', _refreshResources);

  Future<void> _refreshResources() async {
    await Future.wait([_refreshBibleResources(), _refreshGlossResources()]);
  }

  Future<void> _refreshBibleResources() async {
    try {
      final resources = await _resources.getResourcesByType(ResourceType.bible);
      if (listEquals(_bibleResources, resources)) return;
      _setState(() {
        _bibleResources = resources;
      });
    } catch (error, stackTrace) {
      log.error(
        'Failed to load bible resources',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _refreshGlossResources() async {
    try {
      final resources = await _resources.getResourcesByType(ResourceType.gloss);
      if (listEquals(_glossResources, resources)) return;
      _setState(() {
        _glossResources = resources;
      });
    } catch (error, stackTrace) {
      log.error(
        'Failed to load gloss resources',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  void handleZoomForBook(int bookId, double newScale) {
    unawaited(
      _commands.run(
        () => isHebrew(bookId)
            ? _settings.hebrewFontScale.set(newScale)
            : _settings.greekFontScale.set(newScale),
      ),
    );
    refreshFromSettings();
  }

  Future<void> saveFontScale(double scale) => setBibleFontScale(scale);

  Future<void> setHebrewFontScale(double scale) {
    return _commands.run(
      () => _saveSetting(() => _settings.hebrewFontScale.set(scale)),
    );
  }

  Future<void> setGreekFontScale(double scale) {
    return _commands.run(
      () => _saveSetting(() => _settings.greekFontScale.set(scale)),
    );
  }

  Future<void> setBibleFontScale(double scale) {
    return _commands.run(
      () => _saveSetting(() => _settings.bibleFontScale.set(scale)),
    );
  }

  Future<void> setLexiconFontScale(double scale) {
    return _commands.run(
      () => _saveSetting(() => _settings.wordDetailsFontScale.set(scale)),
    );
  }

  Future<void> setWordDetailsFontScale(double scale) =>
      setLexiconFontScale(scale);

  Future<void> setVerseLayout(VerseLayout value) {
    return _commands.run(
      () => _saveSetting(() => _settings.verseLayout.set(value)),
    );
  }

  void setParallelBibleEnabled(bool value) {
    if (_disposed || _parallelBibleEnabled == value) return;
    _parallelBibleEnabled = value;
    notifyListeners();
  }

  void toggleParallelBible() {
    setParallelBibleEnabled(!_parallelBibleEnabled);
  }

  Future<bool> selectBible(String id) => _commands.run(() => _selectBible(id));

  Future<bool> _selectBible(String id) async {
    try {
      await _resources.acquireResource(
        ResourceType.bible,
        id,
        respectDeclineCache: false,
      );
    } on ResourceAcquisitionException {
      return false;
    }
    if (_settings.currentBible.value != id) {
      await _settings.currentBible.set(id);
    }
    refreshFromSettings();
    return true;
  }

  Future<bool> selectGlossLang(String id) =>
      _commands.run(() => _selectGlossLang(id));

  Future<bool> _selectGlossLang(String id) async {
    if (id == _settings.glossLang.value) return false;
    try {
      await _resources.acquireResource(ResourceType.gloss, id);
    } on ResourceAcquisitionException {
      return false;
    }
    await _settings.glossLang.set(id);
    refreshFromSettings();
    return true;
  }

  Future<void> _saveSetting(Future<void> Function() write) async {
    final pending = write();
    refreshFromSettings();
    await pending;
    refreshFromSettings();
  }

  void _onSettingChanged() {
    refreshFromSettings();
  }

  void refreshFromSettings() {
    if (_disposed) return;
    final next = _readSnapshot();
    if (next == _snapshot) return;
    _snapshot = next;
    notifyListeners();
  }

  bool _disposed = false;

  void _setState(VoidCallback fn) {
    if (_disposed) return;
    fn();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final listenable in _settingListenables) {
      listenable.removeListener(_onSettingChanged);
    }
    unawaited(() async {
      await _commands.close();
      super.dispose();
    }());
  }
}
