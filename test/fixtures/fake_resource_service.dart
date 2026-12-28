import 'dart:async';

import 'package:gbt/domains/resources/resource_service.dart';

class FakeResourceService implements ResourceService {
  FakeResourceService({
    this.existingIds,
    this.resourceExistsResult = true,
    this.acquireError,
    Map<String, String>? localPaths,
    this.onAcquired,
    this.textDirection = ResourceLanguageTextDirection.ltr,
    Map<String, ResourceLanguageTextDirection>? textDirections,
  }) : localPaths = localPaths ?? {},
       textDirections = textDirections ?? {};

  Set<String>? existingIds;
  bool resourceExistsResult;
  Object? acquireError;
  Map<String, String> localPaths;
  void Function(ResourceType type, String id)? onAcquired;
  ResourceLanguageTextDirection textDirection;
  final Map<String, ResourceLanguageTextDirection> textDirections;
  final List<String> textDirectionIds = [];
  Completer<void>? acquireGate;
  int acquireCalls = 0;
  int resourceExistsCalls = 0;
  bool? lastRespectDeclineCache;
  final List<String> acquiredIds = [];
  final Map<ResourceType, List<ResourceTypeChangeListener>> _listeners = {};
  int addListenerCalls = 0;
  int removeListenerCalls = 0;

  @override
  Future<bool> resourceExists(ResourceType resourceType, String id) async {
    resourceExistsCalls++;
    return existingIds?.contains(id) ?? resourceExistsResult;
  }

  @override
  Future<String> getResourceLocalPath(ResourceType type, String id) async =>
      localPaths[id] ?? '/mock/$id.db';

  @override
  Future<ResourceHandle> getResourceHandle(
    ResourceType type,
    String id, {
    required ResourceHandleCallback onChange,
  }) async {
    return ResourceHandle(
      path: await getResourceLocalPath(type, id),
      close: () {},
    );
  }

  @override
  Future<ResourceLanguageTextDirection> getTextDirection(
    ResourceType resourceType,
    String id,
  ) async {
    textDirectionIds.add(id);
    return textDirections[id] ?? textDirection;
  }

  @override
  Future<void> acquireResource(
    ResourceType type,
    String id, {
    bool respectDeclineCache = true,
  }) async {
    acquireCalls++;
    lastRespectDeclineCache = respectDeclineCache;
    if (acquireGate != null) await acquireGate!.future;
    final error = acquireError;
    if (error != null) throw error;
    acquiredIds.add(id);
    onAcquired?.call(type, id);
  }

  @override
  void addResourceChangeListener(
    ResourceType type,
    ResourceTypeChangeListener listener,
  ) {
    addListenerCalls++;
    (_listeners[type] ??= []).add(listener);
  }

  @override
  void removeResourceChangeListener(
    ResourceType type,
    ResourceTypeChangeListener listener,
  ) {
    removeListenerCalls++;
    _listeners[type]?.remove(listener);
  }

  int listenerCount(ResourceType type) => _listeners[type]?.length ?? 0;

  void emitResourceChanged(ResourceType type, String id) {
    for (final listener in List.of(_listeners[type] ?? const [])) {
      listener(type, id);
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
