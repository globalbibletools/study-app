import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gbt/resources/resource_service.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';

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
  ReaderSettingsViewModel({
    UserSettings? settings,
    ResourceService? resourceService,
  }) : _settings = settings ?? getIt<UserSettings>(),
       _resourceService = resourceService {
    _snapshot = _readSnapshot();
    _changesSubscription = _settings.changes.listen((_) {
      refreshFromSettings();
    });
  }

  final UserSettings _settings;
  final ResourceService? _resourceService;
  ResourceService get _resources =>
      _resourceService ?? getIt<ResourceService>();

  late final StreamSubscription<SettingsChange> _changesSubscription;
  late _SettingsSnapshot _snapshot;

  double get hebrewFontScale => _settings.hebrewFontScale;

  double get greekFontScale => _settings.greekFontScale;

  double get bibleFontScale => _settings.bibleFontScale;

  double get lexiconFontScale => _settings.wordDetailsFontScale;

  double get wordDetailsFontScale => _settings.wordDetailsFontScale;

  VerseLayout get verseLayout => _settings.verseLayout;

  String get currentBible => _settings.currentBible;

  String get glossLang => _settings.glossLang;

  double get baseFontSize => _settings.baseFontSize;

  List<Resource> _bibleResources = const [];
  List<Resource> get bibleResources => _bibleResources;

  List<Resource> _glossResources = const [];
  List<Resource> get glossResources => _glossResources;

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
    hebrewFontScale: _settings.hebrewFontScale,
    greekFontScale: _settings.greekFontScale,
    bibleFontScale: _settings.bibleFontScale,
    wordDetailsFontScale: _settings.wordDetailsFontScale,
    verseLayout: _settings.verseLayout,
    currentBible: _settings.currentBible,
    glossLang: _settings.glossLang,
  );

  Future<void> refreshResources() async {
    await Future.wait([_refreshBibleResources(), _refreshGlossResources()]);
  }

  Future<void> _refreshBibleResources() async {
    try {
      final resources = await _resources.getResourcesByType(ResourceType.bible);
      if (_disposed) return;
      if (!listEquals(_bibleResources, resources)) {
        _bibleResources = resources;
        notifyListeners();
      }
    } catch (error, stackTrace) {
      log.error(
        'Failed to initialize bible resources',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _refreshGlossResources() async {
    try {
      final resources = await _resources.getResourcesByType(ResourceType.gloss);
      if (_disposed) return;
      if (!listEquals(_glossResources, resources)) {
        _glossResources = resources;
        notifyListeners();
      }
    } catch (error, stackTrace) {
      log.error(
        'Failed to initialize gloss resources',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  void handleZoomForBook(int bookId, double newScale) {
    if (isHebrew(bookId)) {
      _settings.setHebrewFontScale(newScale);
    } else {
      _settings.setGreekFontScale(newScale);
    }
    refreshFromSettings();
  }

  Future<void> saveFontScale(double scale) => setBibleFontScale(scale);

  Future<void> setHebrewFontScale(double scale) async {
    await _settings.setHebrewFontScale(scale);
    refreshFromSettings();
  }

  Future<void> setGreekFontScale(double scale) async {
    await _settings.setGreekFontScale(scale);
    refreshFromSettings();
  }

  Future<void> setBibleFontScale(double scale) async {
    final pending = _settings.setBibleFontScale(scale);
    refreshFromSettings();
    await pending;
    refreshFromSettings();
  }

  Future<void> setLexiconFontScale(double scale) async {
    await _settings.setWordDetailsFontScale(scale);
    refreshFromSettings();
  }

  Future<void> setWordDetailsFontScale(double scale) =>
      setLexiconFontScale(scale);

  Future<void> setVerseLayout(VerseLayout value) async {
    await _settings.setVerseLayout(value);
    refreshFromSettings();
  }

  Future<bool> selectBible(String id) async {
    try {
      await _resources.acquireResource(
        ResourceType.bible,
        id,
        respectDeclineCache: false,
      );
    } on ResourceAcquisitionException {
      return false;
    }
    if (_settings.currentBible != id) {
      await _settings.setCurrentBible(id);
    }
    refreshFromSettings();
    return true;
  }

  Future<bool> selectGlossLang(String id) async {
    if (id == _settings.glossLang) return false;
    try {
      await _resources.acquireResource(ResourceType.gloss, id);
    } on ResourceAcquisitionException {
      return false;
    }
    await _settings.setGlossLang(id);
    refreshFromSettings();
    return true;
  }

  void refreshFromSettings() {
    if (_disposed) return;
    final next = _readSnapshot();
    if (next == _snapshot) return;
    _snapshot = next;
    notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _changesSubscription.cancel();
    super.dispose();
  }
}
