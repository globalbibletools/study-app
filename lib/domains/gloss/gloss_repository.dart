import 'dart:async';
import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/domains/gloss/gloss_result.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/logging/log.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:sqflite/sqflite.dart';

export 'package:gbt/domains/gloss/gloss_result.dart';

class GlossRepository {
  final _resourceService = getIt<ResourceService>();
  late final _resourceRepository = getIt<ResourceRepository>();

  final Map<String, Future<_GlossHandle?>> _entries = {};
  final Map<String, Future<ResourceLanguageTextDirection>> _textDirections = {};
  SettingsRepository? _glossSettings;

  Future<({_GlossHandle handle, Future<_GlossHandle?> entry})> _checkout(
    String langCode,
  ) async {
    while (true) {
      final entry = _entries[langCode] ?? _startOpen(langCode);
      final handle = await entry;
      if (handle == null) continue;
      if (!identical(_entries[langCode], entry)) continue;
      handle.checkout();
      return (handle: handle, entry: entry);
    }
  }

  Future<_GlossHandle?> _startOpen(String langCode) {
    late final Future<_GlossHandle?> entry;
    entry = _openHandle(langCode).then<_GlossHandle?>(
      (handle) => handle,
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_entries[langCode], entry)) {
          _entries.remove(langCode);
        }
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
    _entries[langCode] = entry;
    return entry;
  }

  Future<_GlossHandle> _openHandle(String langCode) async {
    final resourceHandle = await _resourceService.getResourceHandle(
      ResourceType.gloss,
      langCode,
      onChange: (_) => _invalidate(langCode),
    );

    try {
      return _GlossHandle(
        await openDatabase(resourceHandle.path, readOnly: true),
        resourceHandle,
      );
    } catch (_) {
      resourceHandle.close();
      if (!await File(resourceHandle.path).exists()) {
        throw ResourceMissingException(ResourceType.gloss, langCode);
      }
      rethrow;
    }
  }

  Future<void> _invalidate(String langCode) {
    final current = _entries[langCode];
    if (current == null) return Future.value();

    late final Future<_GlossHandle?> closing;
    closing = current
        .then<_GlossHandle?>((handle) async {
          if (handle != null) {
            await handle.retire();
          }
          return null;
        }, onError: (Object _, StackTrace _) async => null)
        .whenComplete(() {
          if (identical(_entries[langCode], closing)) {
            _entries.remove(langCode);
          }
        });
    _entries[langCode] = closing;
    return closing.then((_) {});
  }

  Future<T> _runQuery<T>(
    String langCode,
    Future<T> Function(Database database) query,
  ) async {
    final (:handle, :entry) = await _checkout(langCode);
    try {
      return await query(handle.database);
    } catch (_) {
      final path = handle.database.path;
      if (identical(_entries[langCode], entry)) {
        unawaited(_invalidate(langCode));
      }
      if (!await File(path).exists()) {
        throw ResourceMissingException(ResourceType.gloss, langCode);
      }
      rethrow;
    } finally {
      handle.release();
    }
  }

  Future<GlossResult?> getGloss(String langCode, String wordId) {
    return _runQuery(langCode, (database) async {
      try {
        final query =
            '''
          SELECT t.${GlossSchema.textColText} AS gloss,
                 v.${GlossSchema.versesColIsAi} AS is_ai
          FROM ${GlossSchema.versesTable} v
          LEFT JOIN ${GlossSchema.textTable} t
          ON v.${GlossSchema.versesColText} = t.${GlossSchema.textColId}
          WHERE v.${GlossSchema.versesColWordId} = ?
          ''';
        final words = await database.rawQuery(query, [wordId]);
        if (words.isEmpty) return null;

        final gloss = words.first['gloss'] as String?;
        if (gloss == null || gloss.isEmpty) return null;

        final isAi = (words.first['is_ai'] as int? ?? 0) == 1;
        return GlossResult(gloss: gloss, isAiGenerated: isAi);
      } catch (e, s) {
        error(
          'Error getting gloss for wordId $wordId',
          error: e,
          stackTrace: s,
        );
        rethrow;
      }
    });
  }

  Future<ResourceLanguageTextDirection> getTextDirection(String langCode) {
    _ensureGlossSettingsListener();
    return _textDirections[langCode] ??= _loadTextDirection(langCode);
  }

  void _ensureGlossSettingsListener() {
    if (_glossSettings != null || !getIt.isRegistered<SettingsRepository>()) {
      return;
    }
    final settings = getIt<SettingsRepository>();
    _glossSettings = settings;
    settings.glossLang.addListener(_textDirections.clear);
  }

  Future<ResourceLanguageTextDirection> _loadTextDirection(
    String langCode,
  ) async {
    try {
      final language = await _resourceRepository.getLanguageForResource(
        ResourceType.gloss,
        langCode,
      );
      return language?.textDirection ?? ResourceLanguageTextDirection.ltr;
    } catch (e, stackTrace) {
      _textDirections.remove(langCode);
      error(
        'Failed to load language for gloss $langCode',
        error: e,
        stackTrace: stackTrace,
      );
      return ResourceLanguageTextDirection.ltr;
    }
  }
}

class _GlossHandle {
  _GlossHandle(this.database, this._resourceHandle);

  final Database database;
  final ResourceHandle _resourceHandle;
  int _leases = 0;
  bool _retired = false;
  Completer<void>? _drained;
  Future<void>? _closeFuture;

  void checkout() {
    if (_retired) {
      throw StateError('Cannot check out a retired gloss handle');
    }
    _leases++;
  }

  void release() {
    assert(_leases > 0);
    _leases--;
    if (_leases == 0) {
      final drained = _drained;
      _drained = null;
      drained?.complete();
    }
  }

  Future<void> retire() {
    _retired = true;
    return _closeFuture ??= _closeWhenDrained();
  }

  Future<void> _closeWhenDrained() async {
    if (_leases > 0) {
      final drained = Completer<void>();
      _drained = drained;
      await drained.future;
    }
    try {
      await database.close();
    } catch (_) {
    } finally {
      _resourceHandle.close();
    }
  }
}
