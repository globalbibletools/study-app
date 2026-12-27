import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gbt/domains/resources/resource_service.dart';

class FakeResourceService implements ResourceService {
  FakeResourceService({
    this.existingIds,
    this.resourceExistsResult = true,
    this.language,
    this.acquireError,
    List<Resource>? resources,
  }) : resources = resources ?? const [];

  Set<String>? existingIds;
  bool resourceExistsResult;
  ResourceLanguage? language;
  int languageCalls = 0;
  Object? acquireError;
  List<Resource> resources;
  Completer<void>? acquireGate;
  int acquireCalls = 0;
  bool? lastRespectDeclineCache;
  final List<String> acquiredIds = [];
  final Map<ResourceType, List<ResourceTypeChangeListener>> _listeners = {};
  int addListenerCalls = 0;
  int removeListenerCalls = 0;

  @override
  final ValueNotifier<OutdatedResourceCounts> outdatedResourceCounts =
      ValueNotifier(const OutdatedResourceCounts());

  @override
  Future<bool> resourceExists(ResourceType resourceType, String id) async =>
      existingIds?.contains(id) ?? resourceExistsResult;

  @override
  Future<ResourceLanguage?> getLanguageForResource(
    ResourceType resourceType,
    String id,
  ) async {
    languageCalls++;
    return language;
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
  }

  @override
  Future<List<Resource>> getResourcesByType(
    ResourceType resourceType, {
    bool includeRemoved = true,
    String? langCode,
  }) async => resources;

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
