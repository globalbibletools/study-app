import 'package:flutter/foundation.dart';
import 'package:scripture/scripture.dart';
import 'package:gbt/data/bible_repository.dart';
import 'package:gbt/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';

typedef BibleResourceChangeListener = void Function(String bibleId);

class BibleService {
  final _resourceService = getIt<ResourceService>();
  final _repository = getIt<BibleRepository>();

  String? _currentBibleId;
  ResourceLanguage? _currentLanguage;

  ResourceLanguageTextDirection get currentTextDirection =>
      _currentLanguage?.textDirection ?? ResourceLanguageTextDirection.ltr;

  final List<BibleResourceChangeListener> _resourceChangeListeners = [];
  final _pendingAcquisitions = <String, Future<void>>{};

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
    if (_currentBibleId == id) {
      _currentBibleId = null;
      _currentLanguage = null;
    }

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
    try {
      return await _readChapter(bookId, chapter, bibleId: bibleId);
    } on ResourceMissingException catch (e) {
      if (!acquire) {
        throw ResourceAcquisitionFailedException(
          ResourceType.bible,
          bibleId,
          cause: e,
        );
      }
    }

    await _acquire(bibleId);

    try {
      return await _readChapter(bookId, chapter, bibleId: bibleId);
    } on ResourceMissingException catch (e) {
      throw ResourceAcquisitionFailedException(
        ResourceType.bible,
        bibleId,
        cause: e,
      );
    }
  }

  Future<List<UsfmLine>> _readChapter(
    int bookId,
    int chapter, {
    required String bibleId,
  }) async {
    final lines = await _repository.getChapter(bibleId, bookId, chapter);
    if (_currentBibleId != bibleId) {
      final language = await _resourceService.getLanguageForResource(
        ResourceType.bible,
        bibleId,
      );
      _currentBibleId = bibleId;
      _currentLanguage = language;
    }
    return lines;
  }

  Future<void> _acquire(String bibleId) {
    final pending = _pendingAcquisitions[bibleId];
    if (pending != null) return pending;

    late final Future<void> future;
    future = _resourceService
        .acquireResource(
          ResourceType.bible,
          bibleId,
          respectDeclineCache: false,
        )
        .whenComplete(() {
          if (identical(_pendingAcquisitions[bibleId], future)) {
            _pendingAcquisitions.remove(bibleId);
          }
        });
    _pendingAcquisitions[bibleId] = future;
    return future;
  }
}
