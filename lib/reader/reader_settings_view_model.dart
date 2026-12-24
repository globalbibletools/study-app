import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gbt/resources/resource_service.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';

class ReaderSettingsViewModel extends ChangeNotifier {
  ReaderSettingsViewModel({
    UserSettings? settings,
    ResourceService? resourceService,
  }) : _settings = settings ?? getIt<UserSettings>(),
       _resourceService = resourceService {
    _changesSubscription = _settings.changes.listen((_) {
      refreshFromSettings();
    });
  }

  final UserSettings _settings;
  final ResourceService? _resourceService;
  ResourceService get _resources =>
      _resourceService ?? getIt<ResourceService>();

  late final StreamSubscription<SettingsChange> _changesSubscription;

  late final ValueNotifier<double> _hebrewFontScaleNotifier = ValueNotifier(
    _settings.hebrewFontScale,
  );
  ValueListenable<double> get hebrewFontScale => _hebrewFontScaleNotifier;

  late final ValueNotifier<double> _greekFontScaleNotifier = ValueNotifier(
    _settings.greekFontScale,
  );
  ValueListenable<double> get greekFontScale => _greekFontScaleNotifier;

  late final ValueNotifier<double> _bibleFontScaleNotifier = ValueNotifier(
    _settings.bibleFontScale,
  );
  ValueListenable<double> get bibleFontScale => _bibleFontScaleNotifier;

  late final ValueNotifier<double> _wordDetailsFontScaleNotifier =
      ValueNotifier(_settings.wordDetailsFontScale);
  ValueListenable<double> get lexiconFontScale => _wordDetailsFontScaleNotifier;
  ValueListenable<double> get wordDetailsFontScale =>
      _wordDetailsFontScaleNotifier;

  late final ValueNotifier<VerseLayout> _verseLayoutNotifier = ValueNotifier(
    _settings.verseLayout,
  );
  ValueListenable<VerseLayout> get verseLayout => _verseLayoutNotifier;

  late final ValueNotifier<String> _currentBibleNotifier = ValueNotifier(
    _settings.currentBible,
  );
  ValueListenable<String> get currentBible => _currentBibleNotifier;

  late final ValueNotifier<String> _glossLangNotifier = ValueNotifier(
    _settings.glossLang,
  );
  ValueListenable<String> get glossLang => _glossLangNotifier;

  late final ValueNotifier<bool> _parallelBibleEnabledNotifier = ValueNotifier(
    false,
  );
  ValueListenable<bool> get parallelBibleEnabled =>
      _parallelBibleEnabledNotifier;

  double get baseFontSize => _settings.baseFontSize;

  List<Resource> _bibleResources = const [];
  List<Resource> get bibleResources => _bibleResources;

  List<Resource> _glossResources = const [];
  List<Resource> get glossResources => _glossResources;

  String? get currentBibleName =>
      _resourceNameFor(_bibleResources, _currentBibleNotifier.value);

  String? get currentGlossLanguageName =>
      _resourceNameFor(_glossResources, _glossLangNotifier.value);

  static String? _resourceNameFor(List<Resource> resources, String id) {
    for (final resource in resources) {
      if (resource.id == id) return resource.resourceName;
    }
    return null;
  }

  static bool isHebrew(int bookId) => bookId <= 39;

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

  void setParallelBibleEnabled(bool value) {
    if (_parallelBibleEnabledNotifier.value == value) return;
    _parallelBibleEnabledNotifier.value = value;
    notifyListeners();
  }

  void toggleParallelBible() {
    setParallelBibleEnabled(!_parallelBibleEnabledNotifier.value);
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
    var changed = false;
    changed =
        _setNotifier(_hebrewFontScaleNotifier, _settings.hebrewFontScale) ||
        changed;
    changed =
        _setNotifier(_greekFontScaleNotifier, _settings.greekFontScale) ||
        changed;
    changed =
        _setNotifier(_bibleFontScaleNotifier, _settings.bibleFontScale) ||
        changed;
    changed =
        _setNotifier(
          _wordDetailsFontScaleNotifier,
          _settings.wordDetailsFontScale,
        ) ||
        changed;
    changed =
        _setNotifier(_verseLayoutNotifier, _settings.verseLayout) || changed;
    changed =
        _setNotifier(_currentBibleNotifier, _settings.currentBible) || changed;
    changed = _setNotifier(_glossLangNotifier, _settings.glossLang) || changed;
    if (changed) notifyListeners();
  }

  static bool _setNotifier<T>(ValueNotifier<T> notifier, T value) {
    if (notifier.value == value) return false;
    notifier.value = value;
    return true;
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _changesSubscription.cancel();
    _hebrewFontScaleNotifier.dispose();
    _greekFontScaleNotifier.dispose();
    _bibleFontScaleNotifier.dispose();
    _wordDetailsFontScaleNotifier.dispose();
    _verseLayoutNotifier.dispose();
    _currentBibleNotifier.dispose();
    _glossLangNotifier.dispose();
    _parallelBibleEnabledNotifier.dispose();
    super.dispose();
  }
}
