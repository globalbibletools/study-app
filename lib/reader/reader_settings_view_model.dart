import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/data/setting.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';

class ReaderSettingsViewModel extends ChangeNotifier {
  final _settings = getIt<SettingsRepository>();
  late final _resources = getIt<ResourceService>();
  final _resourceRepository = getIt<ResourceRepository>();
  final _commands = SerialQueue();
  late final StreamSubscription<List<Resource>> _bibleSubscription;
  late final StreamSubscription<List<Resource>> _glossSubscription;

  ReaderSettingsViewModel() {
    _bibleSubscription = _resourceRepository
        .watchResourcesByType(ResourceType.bible)
        .listen(
          _onBibleResources,
          onError: (Object error, StackTrace stackTrace) {
            log.error(
              'Failed to load bible resources',
              error: error,
              stackTrace: stackTrace,
            );
          },
        );
    _glossSubscription = _resourceRepository
        .watchResourcesByType(ResourceType.gloss)
        .listen(
          _onGlossResources,
          onError: (Object error, StackTrace stackTrace) {
            log.error(
              'Failed to load gloss resources',
              error: error,
              stackTrace: stackTrace,
            );
          },
        );
  }

  Setting<double> get hebrewFontScale => _settings.hebrewFontScale;

  Setting<double> get greekFontScale => _settings.greekFontScale;

  Setting<double> get bibleFontScale => _settings.bibleFontScale;

  Setting<double> get wordDetailsFontScale => _settings.wordDetailsFontScale;

  Setting<VerseLayout> get verseLayout => _settings.verseLayout;

  Setting<String> get currentBible => _settings.currentBible;

  Setting<String> get glossLang => _settings.glossLang;

  bool _parallelBibleEnabled = false;
  bool get parallelBibleEnabled => _parallelBibleEnabled;

  List<Resource> _bibleResources = const [];
  List<Resource> get bibleResources => UnmodifiableListView(_bibleResources);

  List<Resource> _glossResources = const [];
  List<Resource> get glossResources => UnmodifiableListView(_glossResources);

  String? get currentBibleName =>
      _resourceNameFor(_bibleResources, currentBible.value);

  String? get currentGlossLanguageName =>
      _resourceNameFor(_glossResources, glossLang.value);

  static String? _resourceNameFor(List<Resource> resources, String id) {
    for (final resource in resources) {
      if (resource.id == id) return resource.resourceName;
    }
    return null;
  }

  static bool isHebrew(int bookId) => bookId <= 39;

  void _onBibleResources(List<Resource> resources) {
    if (_disposed || listEquals(_bibleResources, resources)) return;
    _setState(() {
      _bibleResources = resources;
    });
  }

  void _onGlossResources(List<Resource> resources) {
    if (_disposed || listEquals(_glossResources, resources)) return;
    _setState(() {
      _glossResources = resources;
    });
  }

  void handleZoomForBook(int bookId, double newScale) {
    unawaited(
      _commands.run(
        () => isHebrew(bookId)
            ? _settings.hebrewFontScale.set(newScale)
            : _settings.greekFontScale.set(newScale),
      ),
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
    return true;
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
    unawaited(_bibleSubscription.cancel());
    unawaited(_glossSubscription.cancel());
    unawaited(() async {
      await _commands.close();
      super.dispose();
    }());
  }
}
