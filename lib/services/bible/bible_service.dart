import 'package:flutter/foundation.dart';
import 'package:scripture/scripture.dart';
import 'package:gbt/services/bible/bible_database.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';

typedef BibleResourceChangeListener = void Function(String bibleId);

class BibleService {
  final _resourceService = getIt<ResourceService>();

  BibleDatabase? _db;
  String? _openBibleId;
  ResourceLanguage? _currentLanguage;

  ResourceLanguageTextDirection get currentTextDirection =>
      _currentLanguage?.textDirection ?? ResourceLanguageTextDirection.ltr;

  final List<BibleResourceChangeListener> _resourceChangeListeners = [];
  final _pendingOpens = <String, Future<bool>>{};

  BibleService() {
    _resourceService.addResourceChangeListener(
      ResourceType.bible,
      _onBibleResourceChanged,
    );
  }

  void addBibleResourceChangeListener(BibleResourceChangeListener listener) {
    _resourceChangeListeners.add(listener);
  }

  void removeBibleResourceChangeListener(BibleResourceChangeListener listener) {
    _resourceChangeListeners.remove(listener);
  }

  void _onBibleResourceChanged(ResourceType type, String id) {
    if (_openBibleId == null || id != _openBibleId) return;

    _close();

    for (final listener in _resourceChangeListeners) {
      try {
        listener(id);
      } catch (e, stackTrace) {
        debugPrint('Bible resource change listener threw: $e\n$stackTrace');
      }
    }
  }

  Future<bool> bibleExists(String bibleId) async {
    return _resourceService.resourceExists(ResourceType.bible, bibleId);
  }

  Future<List<UsfmLine>> getChapter(
    int bookId,
    int chapter, {
    required String bibleId,
    bool acquire = true,
  }) async {
    final opened = await _ensureOpenForBible(bibleId, acquire: acquire);
    if (!opened) return [];

    final db = _db;
    if (db == null || _openBibleId != bibleId) return [];
    return db.getChapter(bookId, chapter);
  }

  Future<bool> _ensureOpenForBible(String bibleId, {required bool acquire}) {
    if (_openBibleId == bibleId && _db != null) return Future.value(true);

    final pending = _pendingOpens[bibleId];
    if (pending != null) return pending;

    final future = _openWithAcquisition(bibleId, acquire: acquire).whenComplete(
      () {
        _pendingOpens.remove(bibleId);
      },
    );
    _pendingOpens[bibleId] = future;
    return future;
  }

  Future<bool> _openWithAcquisition(
    String bibleId, {
    required bool acquire,
  }) async {
    if (await _tryOpenForBible(bibleId)) return true;
    if (!acquire) return false;

    try {
      await _resourceService.acquireResource(
        ResourceType.bible,
        bibleId,
        respectDeclineCache: false,
      );
    } on ResourceAcquisitionException {
      return false;
    }

    return _tryOpenForBible(bibleId);
  }

  Future<bool> _tryOpenForBible(String bibleId) async {
    try {
      await _openForBible(bibleId);
      return true;
    } on ResourceMissingException {
      return false;
    }
  }

  Future<void> _openForBible(String bibleId) async {
    final path = await _resourceService.getResourceLocalPath(
      ResourceType.bible,
      bibleId,
    );
    final language = await _resourceService.getLanguageForResource(
      ResourceType.bible,
      bibleId,
    );

    await _close();

    _db = await BibleDatabase.open(path);
    _openBibleId = bibleId;
    _currentLanguage = language;
  }

  Future<void> _close() async {
    final db = _db;
    _db = null;
    _openBibleId = null;
    _currentLanguage = null;
    if (db != null) {
      await db.close();
    }
  }
}
