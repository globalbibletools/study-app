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
    if (_openBibleId != bibleId || _db == null) {
      await _ensureOpenForBible(bibleId, acquire: acquire);
    }

    final db = _db;
    if (db == null || _openBibleId != bibleId) {
      throw ResourceAcquisitionFailedException(ResourceType.bible, bibleId);
    }
    return db.getChapter(bookId, chapter);
  }

  final _pendingOpens = <String, Future<void>>{};

  Future<void> _ensureOpenForBible(String bibleId, {required bool acquire}) {
    final pending = _pendingOpens[bibleId];
    if (pending != null) return pending;

    final future = _openForBibleOrAcquire(bibleId, acquire: acquire)
        .whenComplete(() {
          _pendingOpens.remove(bibleId);
        });
    _pendingOpens[bibleId] = future;
    return future;
  }

  Future<void> _openForBibleOrAcquire(
    String bibleId, {
    required bool acquire,
  }) async {
    try {
      await _openForBible(bibleId);
      return;
    } on ResourceMissingException catch (e) {
      if (!acquire) {
        throw ResourceAcquisitionFailedException(
          ResourceType.bible,
          bibleId,
          cause: e,
        );
      }
    }

    await _resourceService.acquireResource(
      ResourceType.bible,
      bibleId,
      respectDeclineCache: false,
    );

    try {
      await _openForBible(bibleId);
    } on ResourceMissingException catch (e) {
      throw ResourceAcquisitionFailedException(
        ResourceType.bible,
        bibleId,
        cause: e,
      );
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
