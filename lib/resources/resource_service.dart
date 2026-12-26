import 'package:gbt/services/logging/log.dart';

import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/resources/cancel_token.dart';
import 'package:gbt/resources/download_service.dart';
import 'package:gbt/resources/remote_asset_service.dart';
import 'package:gbt/resources/resource.dart';
import 'package:gbt/resources/resource_acquisition.dart';
import 'package:gbt/resources/resource_database.dart';
import 'package:gbt/resources/resource_language.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';

export 'package:gbt/resources/resource.dart';
export 'package:gbt/resources/resource_acquisition.dart';
export 'package:gbt/resources/resource_language.dart';
export 'package:gbt/resources/resource_database.dart' show PathMatcher;

typedef ResourceChangeListener = void Function(ResourceType type);
typedef ResourceTypeChangeListener =
    void Function(ResourceType type, String id);

enum ResourceHandleAction { delete, replace }

typedef ResourceHandleCallback =
    Future<void> Function(ResourceHandle handle, ResourceHandleAction action);

class ResourceHandle {
  const ResourceHandle({required this.path, required this.close});

  final String path;
  final void Function() close;
}

class ResourceTypeConfig {
  final String localPathTemplate;
  final String urlTemplate;
  final String? streamingUrlTemplate;
  final String? prebundledPathTemplate;
  final String manifestPath;

  const ResourceTypeConfig({
    required this.localPathTemplate,
    required this.urlTemplate,
    required this.manifestPath,
    this.streamingUrlTemplate,
    this.prebundledPathTemplate,
  });

  String manifestUrl(String baseHost) => '$baseHost/$manifestPath';
}

class ResourceMissingException implements Exception {
  final ResourceType resourceType;
  final String id;

  ResourceMissingException(this.resourceType, this.id);

  @override
  String toString() =>
      'ResourceMissingException: resourceType=$resourceType, id=$id';
}

class ResourceInUseException implements Exception {
  final ResourceType resourceType;
  final String id;

  ResourceInUseException(this.resourceType, this.id);

  @override
  String toString() =>
      'ResourceInUseException: resourceType=$resourceType, id=$id';
}

class ResourceService {
  static const Map<ResourceType, ResourceTypeConfig> resourceConfigs = {
    ResourceType.gloss: ResourceTypeConfig(
      localPathTemplate: 'glosses/{id}.db',
      urlTemplate: 'glosses/v1/{id}.db.zip',
      prebundledPathTemplate: 'databases/{id}.db',
      manifestPath: 'glosses/v1/manifest.jsonl',
    ),
    ResourceType.bible: ResourceTypeConfig(
      localPathTemplate: 'bibles/{id}.db',
      urlTemplate: 'bibles/v1/{id}.db.zip',
      prebundledPathTemplate: 'databases/{id}.db',
      manifestPath: 'bibles/v1/manifest.jsonl',
    ),
    ResourceType.audio: ResourceTypeConfig(
      localPathTemplate: 'audio/{id}',
      urlTemplate: 'audio/v1/{id}.zip',
      streamingUrlTemplate: 'audio/v1/{id}',
      manifestPath: 'audio/v1/manifest.jsonl',
    ),
  };

  static const _declineRepromptDelay = Duration(hours: 1);
  static const _defaultFileHolderReleaseTimeout = Duration(seconds: 10);

  final Duration _fileHolderReleaseTimeout;
  final _downloadService = getIt<DownloadService>();
  final _assetService = getIt<RemoteAssetService>();
  final ResourceAcquisitionUi _acquisitionUi;

  final ResourceDatabase _resourceDatabase = ResourceDatabase();

  final _declinedAt = <String, DateTime>{};
  final _inFlightAcquisitions = <String, Future<void>>{};
  final Map<(ResourceType, String), List<_RegisteredResourceHandle>> _handles =
      {};
  final Map<(ResourceType, String), Future<void>> _fileOperations = {};

  final outdatedResourceCounts = ValueNotifier<OutdatedResourceCounts>(
    const OutdatedResourceCounts(),
  );

  final Map<ResourceType, ResourceTypeListenerGroup> _listeners = {
    for (final type in ResourceType.values) type: ResourceTypeListenerGroup(),
  };

  void addResourceTypeChangeListener(
    ResourceType type,
    ResourceChangeListener listener,
  ) {
    _listeners[type]?.addTypeListener(listener);
  }

  void removeResourceTypeChangeListener(
    ResourceType type,
    ResourceChangeListener listener,
  ) {
    _listeners[type]?.removeTypeListener(listener);
  }

  void addResourceChangeListener(
    ResourceType type,
    ResourceTypeChangeListener listener,
  ) {
    _listeners[type]?.addResourceListener(listener);
  }

  void removeResourceChangeListener(
    ResourceType type,
    ResourceTypeChangeListener listener,
  ) {
    _listeners[type]?.removeResourceListener(listener);
  }

  Future<void> _recomputeOutdatedCounts() async {
    final byType = await _resourceDatabase.countOutdatedResourcesByType();
    final total = byType.values.fold(0, (sum, n) => sum + n);
    outdatedResourceCounts.value = OutdatedResourceCounts(
      total: total,
      byType: byType,
    );
  }

  void _notifyTypeResourceChange(ResourceType type) {
    _recomputeOutdatedCounts();
    _listeners[type]?.notifyTypeListeners(type);
  }

  void _notifyResourceChange(ResourceType type, String id) {
    _listeners[type]?.notifyResourceListeners(type, id);
  }

  ResourceService({
    required ResourceAcquisitionUi acquisitionUi,
    Duration fileHolderReleaseTimeout = _defaultFileHolderReleaseTimeout,
  }) : _acquisitionUi = acquisitionUi,
       _fileHolderReleaseTimeout = fileHolderReleaseTimeout {
    _recomputeOutdatedCounts();
  }

  Future<List<Resource>> getResourcesByType(
    ResourceType resourceType, {
    bool includeRemoved = true,
    String? langCode,
  }) async {
    return _resourceDatabase.getAllForType(
      resourceType,
      includeRemoved: includeRemoved,
      langCode: langCode,
    );
  }

  Future<List<ResourceLanguage>> getLanguages() async {
    return _resourceDatabase.getAllLanguages();
  }

  Future<List<Resource>> getResourcesByPath(
    ResourceType resourceType,
    List<PathMatcher> path,
  ) async {
    return _resourceDatabase.queryByPath(resourceType, path);
  }

  Future<ResourceLanguage?> getLanguageForResource(
    ResourceType resourceType,
    String id,
  ) async {
    return _resourceDatabase.getLanguageForResource(resourceType, id);
  }

  Future<bool> resourceExists(ResourceType resourceType, String id) async {
    try {
      await getResourceLocalPath(resourceType, id);
      return true;
    } on ResourceMissingException {
      return false;
    }
  }

  Future<String> getResourceLocalPath(ResourceType resourceType, String id) {
    return _serializeFileOperation(
      resourceType,
      id,
      () => _resolveAvailablePath(resourceType, id),
    );
  }

  Future<ResourceHandle> getResourceHandle(
    ResourceType resourceType,
    String id, {
    required ResourceHandleCallback onChange,
  }) {
    return _serializeFileOperation(resourceType, id, () async {
      final filePath = await _resolveAvailablePath(resourceType, id);
      late final ResourceHandle handle;
      handle = ResourceHandle(
        path: filePath,
        close: () => _unregisterHandle(resourceType, id, handle),
      );
      final key = (resourceType, id);
      (_handles[key] ??= []).add(
        _RegisteredResourceHandle(handle: handle, onChange: onChange),
      );
      return handle;
    });
  }

  Future<String> _resolveAvailablePath(
    ResourceType resourceType,
    String id,
  ) async {
    final installed = await _resourceDatabase.isInstalled(resourceType, id);
    if (!installed) {
      throw ResourceMissingException(resourceType, id);
    }

    final filePath = await _resolveLocalFilePath(resourceType, id);
    final pathType = await FileSystemEntity.type(filePath);
    if (pathType == FileSystemEntityType.notFound) {
      throw ResourceMissingException(resourceType, id);
    }

    return filePath;
  }

  void _unregisterHandle(
    ResourceType resourceType,
    String id,
    ResourceHandle handle,
  ) {
    final key = (resourceType, id);
    final handles = _handles[key];
    if (handles == null) return;
    handles.removeWhere((registered) => identical(registered.handle, handle));
    if (handles.isEmpty) {
      _handles.remove(key);
    }
  }

  Future<void> _notifyHandles(
    ResourceType resourceType,
    String id,
    ResourceHandleAction action,
  ) async {
    final handles = List<_RegisteredResourceHandle>.of(
      _handles[(resourceType, id)] ?? const [],
    );
    if (handles.isEmpty) return;

    Future<void> notify(_RegisteredResourceHandle registered) async {
      try {
        await registered.onChange(registered.handle, action);
      } catch (e, stackTrace) {
        error(
          'Resource handle callback threw',
          error: e,
          stackTrace: stackTrace,
        );
      }
    }

    try {
      await Future.wait(handles.map(notify)).timeout(_fileHolderReleaseTimeout);
    } on TimeoutException {
      throw ResourceInUseException(resourceType, id);
    }
  }

  Future<T> _serializeFileOperation<T>(
    ResourceType resourceType,
    String id,
    Future<T> Function() action,
  ) async {
    final key = (resourceType, id);
    final previous = _fileOperations[key] ?? Future<void>.value();
    final gate = Completer<void>();
    _fileOperations[key] = gate.future;
    try {
      await previous;
      return await action();
    } finally {
      if (identical(_fileOperations[key], gate.future)) {
        _fileOperations.remove(key);
      }
      gate.complete();
    }
  }

  Future<String> getResourceStreamingUrl(
    ResourceType resourceType,
    String id,
  ) async {
    final config = resourceConfigs[resourceType];
    if (config == null) {
      throw Exception('Config not found for resource ${resourceType.name}');
    }

    final template = config.streamingUrlTemplate;
    if (template == null) {
      throw Exception(
        "Config for resource ${resourceType.name} does not support streaming",
      );
    }

    final path = template.replaceAll('{id}', id);
    return "${_assetService.baseHost}/$path";
  }

  Future<void> deleteResource(ResourceType resourceType, String id) async {
    await _serializeFileOperation(resourceType, id, () async {
      await _notifyHandles(resourceType, id, ResourceHandleAction.delete);
      await _resourceDatabase.setInstallState(id, InstallState.notInstalled);

      final filePath = await _resolveLocalFilePath(resourceType, id);
      switch (await FileSystemEntity.type(filePath)) {
        case FileSystemEntityType.file:
          await File(filePath).delete();
        case FileSystemEntityType.directory:
          await Directory(filePath).delete(recursive: true);
        default:
          break;
      }

      _notifyTypeResourceChange(resourceType);
      _notifyResourceChange(resourceType, id);
    });
  }

  Future<void> acquireResource(
    ResourceType type,
    String id, {
    bool respectDeclineCache = true,
  }) {
    final key = _acquisitionKey(type, id);
    final pending = _inFlightAcquisitions[key];
    if (pending != null) return pending;

    final future =
        _acquireResource(
          type,
          id,
          respectDeclineCache: respectDeclineCache,
        ).whenComplete(() {
          _inFlightAcquisitions.remove(key);
        });
    _inFlightAcquisitions[key] = future;
    return future;
  }

  Future<void> _acquireResource(
    ResourceType type,
    String id, {
    required bool respectDeclineCache,
  }) async {
    final key = _acquisitionKey(type, id);
    if (await resourceExists(type, id)) return;

    if (respectDeclineCache && _wasDeclinedRecently(key)) {
      throw ResourceAcquisitionDeclinedException(type, id);
    }

    final resource = await _resourceDatabase.getResource(type, id);
    if (resource == null) {
      throw ResourceAcquisitionFailedException(
        type,
        id,
        message: 'Resource is not in the catalog',
      );
    }

    final request = ResourceAcquisitionRequest(
      type: type,
      id: id,
      displayName: resource.resourceName.isNotEmpty
          ? resource.resourceName
          : resource.id,
      sizeBytes: resource.installableDetails?.size,
      download: (progress, cancelToken) => downloadResource(
        type,
        id,
        onProgress: (value) => progress.value = value,
        cancelToken: cancelToken,
      ),
    );

    ResourceAcquisitionOutcome outcome;
    try {
      outcome = await _acquisitionUi(request);
    } on DownloadCanceledException {
      outcome = ResourceAcquisitionOutcome.declined;
    } catch (e) {
      throw ResourceAcquisitionFailedException(type, id, cause: e);
    }

    switch (outcome) {
      case ResourceAcquisitionOutcome.acquired:
        _declinedAt.remove(key);
        return;
      case ResourceAcquisitionOutcome.declined:
        _declinedAt[key] = clock.now();
        throw ResourceAcquisitionDeclinedException(type, id);
      case ResourceAcquisitionOutcome.failed:
        throw ResourceAcquisitionFailedException(type, id);
    }
  }

  String _acquisitionKey(ResourceType type, String id) => '${type.name}:$id';

  bool _wasDeclinedRecently(String key) {
    final declinedAt = _declinedAt[key];
    if (declinedAt == null) return false;
    return clock.now().difference(declinedAt) < _declineRepromptDelay;
  }

  Future<void> downloadResource(
    ResourceType resourceType,
    String id, {
    ValueChanged<double>? onProgress,
    required CancelToken cancelToken,
  }) async {
    final filePath = await _resolveLocalFilePath(resourceType, id);

    final remoteUrl = await _resolveUrl(resourceType, id);
    final version = await _resourceDatabase.getResourceVersion(
      resourceType,
      id,
    );

    var url = Uri.parse(remoteUrl);
    if (version != null) {
      url = url.replace(
        queryParameters: {...url.queryParameters, 'v': version},
      );
    }

    info('Downloading glosses for $id from $remoteUrl');

    try {
      await _downloadService.downloadZip(
        url: url.toString(),
        localPath: filePath,
        onProgress: onProgress,
        cancelToken: cancelToken,
        replaceFile: (replace) =>
            _serializeFileOperation(resourceType, id, () async {
              await _notifyHandles(
                resourceType,
                id,
                ResourceHandleAction.replace,
              );
              if (cancelToken.isCancelled) throw DownloadCanceledException();
              await replace();
            }),
      );

      if (cancelToken.isCancelled) throw DownloadCanceledException();

      await _resourceDatabase.setInstallState(id, InstallState.installed);

      info('Gloss download successful.');
      _notifyTypeResourceChange(resourceType);
      _notifyResourceChange(resourceType, id);
    } catch (e, stack) {
      error('Gloss download failed for $id', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<String> _resolveLocalFilePath(
    ResourceType resourceType,
    String id,
  ) async {
    final config = resourceConfigs[resourceType];
    if (config == null) {
      throw Exception('Config not found for resource ${resourceType.name}');
    }

    final relativePath = config.localPathTemplate.replaceAll('{id}', id);
    final docDir = await getApplicationDocumentsDirectory();
    return join(docDir.path, relativePath);
  }

  Future<String> _resolveUrl(ResourceType resourceType, String id) async {
    final config = resourceConfigs[resourceType];
    if (config == null) {
      throw Exception('Config not found for resource ${resourceType.name}');
    }

    final path = config.urlTemplate.replaceAll('{id}', id);
    return "${_assetService.baseHost}/$path";
  }

  Future<void> refreshResources() async {
    for (final type in ResourceType.values) {
      try {
        final config = resourceConfigs[type];
        if (config == null) continue;

        final manifestUrl = config.manifestUrl(_assetService.baseHost);
        info('Refreshing ${type.name} resources from $manifestUrl');

        final entries = await _downloadService.getJsonl(
          manifestUrl,
          convert: (json) => Resource.fromJson(json, type: type),
        );

        debugPrint('${type.name} manifest contained ${entries.length} entries');

        await _resourceDatabase.updateResourcesFromManifest(type, entries);
        _notifyTypeResourceChange(type);
      } catch (error) {
        debugPrint('${type.name} manifest update error: $error');
      }
    }
  }

  static const String languagesManifestPath = 'languages.jsonl';

  Future<void> refreshLanguages() async {
    try {
      final manifestUrl = '${_assetService.baseHost}/$languagesManifestPath';
      info('Refreshing languages from $manifestUrl');

      final languages = await _downloadService.getJsonl(
        manifestUrl,
        convert: (json) => ResourceLanguage.fromJson(json),
      );

      debugPrint('Language manifest contained ${languages.length} entries');

      await _resourceDatabase.updateLanguagesFromManifest(languages);
    } catch (error) {
      debugPrint('Language manifest update error: $error');
    }
  }

  Future<void> refresh() async {
    await refreshLanguages();
    await refreshResources();
  }
}

class ResourceTypeListenerGroup {
  final List<ResourceChangeListener> typeListeners = [];
  final List<ResourceTypeChangeListener> resourceListeners = [];

  void notifyTypeListeners(ResourceType type) {
    final listeners = typeListeners;

    for (final listener in listeners) {
      try {
        listener(type);
      } catch (e, stackTrace) {
        error(
          'Resource change listener threw',
          error: e,
          stackTrace: stackTrace,
        );
      }
    }
  }

  void notifyResourceListeners(ResourceType type, String id) {
    final listeners = resourceListeners;

    for (final listener in listeners) {
      try {
        listener(type, id);
      } catch (e, stackTrace) {
        error(
          'Resource change listener threw',
          error: e,
          stackTrace: stackTrace,
        );
      }
    }
  }

  void addTypeListener(ResourceChangeListener listener) {
    typeListeners.add(listener);
  }

  void removeTypeListener(ResourceChangeListener listener) {
    typeListeners.remove(listener);
  }

  void addResourceListener(ResourceTypeChangeListener listener) {
    resourceListeners.add(listener);
  }

  void removeResourceListener(ResourceTypeChangeListener listener) {
    resourceListeners.remove(listener);
  }
}

class _RegisteredResourceHandle {
  const _RegisteredResourceHandle({
    required this.handle,
    required this.onChange,
  });

  final ResourceHandle handle;
  final ResourceHandleCallback onChange;
}
