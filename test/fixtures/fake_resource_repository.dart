import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/domains/resources/resource_database.dart';
import 'package:gbt/domains/resources/resource_language.dart';
import 'package:gbt/domains/resources/resource_repository.dart';

class FakeResourceRepository extends Fake implements ResourceRepository {
  FakeResourceRepository({
    List<Resource> resources = const [],
    OutdatedResourceCounts outdatedCounts = const OutdatedResourceCounts(),
    this.language,
    List<ResourceLanguage> languages = const [],
    Map<ResourceType, Object> watchErrors = const {},
  }) : _outdatedCounts = outdatedCounts,
       watchErrors = Map.of(watchErrors) {
    _languages.addAll(languages);
    if (_languages.isEmpty && language != null) {
      _languages.add(language!);
    }
    for (final resource in resources) {
      (_resources[resource.type] ??= []).add(resource);
    }
  }

  final Map<ResourceType, List<Resource>> _resources = {};
  OutdatedResourceCounts _outdatedCounts;
  ResourceLanguage? language;
  int languageCalls = 0;
  final List<ResourceLanguage> _languages = [];
  final Map<ResourceType, Object> watchErrors;
  Completer<void>? watchGate;
  final Map<ResourceType, List<_ResourceWatch>> _resourceWatchers = {};
  final Map<ResourceType, List<_SingleResourceWatch>> _singleResourceWatchers =
      {};
  final Map<ResourceType, List<_PathResourceWatch>> _pathResourceWatchers = {};
  final List<_OutdatedWatch> _outdatedWatchers = [];
  final List<_LanguageWatch> _languageWatchers = [];
  final List<({ResourceType type, String id})> singleWatchRequests = [];
  final List<({ResourceType type, List<PathMatcher> path})> pathWatchRequests =
      [];
  final List<({ResourceType type, bool includeRemoved, String? langCode})>
  resourceWatchRequests = [];
  int outdatedWatchRequests = 0;
  int languageWatchRequests = 0;

  void setResources(ResourceType type, List<Resource> resources) {
    _resources[type] = List.of(resources);
    for (final watch in List.of(_resourceWatchers[type] ?? const [])) {
      watch.emit(
        _filter(
          type,
          includeRemoved: watch.includeRemoved,
          langCode: watch.langCode,
        ),
      );
    }
    for (final watch in List.of(_singleResourceWatchers[type] ?? const [])) {
      watch.emit(resources.where((r) => r.id == watch.id).firstOrNull);
    }
    for (final watch in List.of(_pathResourceWatchers[type] ?? const [])) {
      watch.emit(
        resources
            .where((resource) => _matchesPath(resource, watch.path))
            .toList(),
      );
    }
  }

  bool _matchesPath(Resource resource, List<PathMatcher> path) {
    final segments = resource.id.split('/');
    if (segments.length != path.length) return false;
    for (var i = 0; i < path.length; i++) {
      final matcher = path[i].toString();
      if (matcher == const PathMatcher.any().toString()) continue;
      if (segments[i] != matcher) return false;
    }
    return true;
  }

  void emitResourceError(ResourceType type, Object error) {
    for (final watch in List.of(_resourceWatchers[type] ?? const [])) {
      watch.controller.addError(error, StackTrace.current);
    }
  }

  void setOutdatedCounts(OutdatedResourceCounts counts) {
    _outdatedCounts = counts;
    for (final watch in List.of(_outdatedWatchers)) {
      if (!watch.controller.isClosed) watch.controller.add(counts);
    }
  }

  void setLanguages(List<ResourceLanguage> languages) {
    _languages
      ..clear()
      ..addAll(languages);
    for (final watch in List.of(_languageWatchers)) {
      watch.emit(List.unmodifiable(_languages));
    }
  }

  int resourceWatcherCount(ResourceType type) =>
      _resourceWatchers[type]?.length ?? 0;

  int get outdatedWatcherCount => _outdatedWatchers.length;

  int get languageWatcherCount => _languageWatchers.length;

  List<Resource> _filter(
    ResourceType type, {
    required bool includeRemoved,
    required String? langCode,
  }) {
    return (_resources[type] ?? const []).where((resource) {
      if (!includeRemoved &&
          resource.installableDetails?.serverState == ServerState.removed) {
        return false;
      }
      if (langCode != null &&
          resource.langCode != null &&
          resource.langCode != langCode) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<List<Resource>> getResourcesByType(
    ResourceType resourceType, {
    bool includeRemoved = true,
    String? langCode,
  }) async {
    return _filter(
      resourceType,
      includeRemoved: includeRemoved,
      langCode: langCode,
    );
  }

  @override
  Future<List<Resource>> getResourcesByPath(
    ResourceType resourceType,
    List<PathMatcher> path,
  ) async {
    if (path.isEmpty) {
      throw Exception('Cannot query resources with an empty path');
    }
    return (_resources[resourceType] ?? const [])
        .where((resource) => _matchesPath(resource, path))
        .toList();
  }

  @override
  Stream<Resource?> watchResource(ResourceType resourceType, String id) {
    singleWatchRequests.add((type: resourceType, id: id));
    late final _SingleResourceWatch watch;
    final controller = StreamController<Resource?>(
      sync: true,
      onCancel: () {
        _singleResourceWatchers[resourceType]?.remove(watch);
      },
    );
    watch = _SingleResourceWatch(id: id, controller: controller);
    (_singleResourceWatchers[resourceType] ??= []).add(watch);
    scheduleMicrotask(() {
      if (controller.isClosed) return;
      final error = watchErrors[resourceType];
      if (error != null) {
        controller.addError(error, StackTrace.current);
        return;
      }
      controller.add(
        (_resources[resourceType] ?? const [])
            .where((resource) => resource.id == id)
            .firstOrNull,
      );
    });
    return controller.stream;
  }

  @override
  Stream<List<Resource>> watchResourcesByPath(
    ResourceType resourceType,
    List<PathMatcher> path,
  ) {
    if (path.isEmpty) {
      throw Exception('Cannot query resources with an empty path');
    }
    pathWatchRequests.add((type: resourceType, path: path));
    late final _PathResourceWatch watch;
    final controller = StreamController<List<Resource>>(
      sync: true,
      onCancel: () {
        _pathResourceWatchers[resourceType]?.remove(watch);
      },
    );
    watch = _PathResourceWatch(path: path, controller: controller);
    (_pathResourceWatchers[resourceType] ??= []).add(watch);
    scheduleMicrotask(() {
      if (controller.isClosed) return;
      final error = watchErrors[resourceType];
      if (error != null) {
        controller.addError(error, StackTrace.current);
        return;
      }
      controller.add(
        (_resources[resourceType] ?? const [])
            .where((resource) => _matchesPath(resource, path))
            .toList(),
      );
    });
    return controller.stream;
  }

  int singleResourceWatcherCount(ResourceType type, String id) =>
      _singleResourceWatchers[type]?.where((watch) => watch.id == id).length ??
      0;

  int pathResourceWatcherCount(ResourceType type) =>
      _pathResourceWatchers[type]?.length ?? 0;

  @override
  Future<Resource?> getResource(ResourceType resourceType, String id) async {
    return (_resources[resourceType] ?? const [])
        .where((resource) => resource.id == id)
        .firstOrNull;
  }

  @override
  Future<ResourceLanguage?> getLanguageForResource(
    ResourceType resourceType,
    String id,
  ) async {
    languageCalls++;
    return language;
  }

  @override
  Stream<List<Resource>> watchResourcesByType(
    ResourceType resourceType, {
    bool includeRemoved = true,
    String? langCode,
  }) {
    resourceWatchRequests.add((
      type: resourceType,
      includeRemoved: includeRemoved,
      langCode: langCode,
    ));
    late final _ResourceWatch watch;
    final controller = StreamController<List<Resource>>(
      sync: true,
      onCancel: () {
        _resourceWatchers[resourceType]?.remove(watch);
      },
    );
    watch = _ResourceWatch(
      controller: controller,
      includeRemoved: includeRemoved,
      langCode: langCode,
    );
    (_resourceWatchers[resourceType] ??= []).add(watch);
    scheduleMicrotask(() async {
      final pendingGate = watchGate;
      if (pendingGate != null) await pendingGate.future;
      if (controller.isClosed) return;
      final error = watchErrors[resourceType];
      if (error != null) {
        controller.addError(error, StackTrace.current);
        return;
      }
      controller.add(
        _filter(
          resourceType,
          includeRemoved: includeRemoved,
          langCode: langCode,
        ),
      );
    });
    return controller.stream;
  }

  @override
  Stream<List<ResourceLanguage>> watchLanguages() {
    languageWatchRequests++;
    late final _LanguageWatch watch;
    final controller = StreamController<List<ResourceLanguage>>(
      sync: true,
      onCancel: () {
        _languageWatchers.remove(watch);
      },
    );
    watch = _LanguageWatch(controller);
    _languageWatchers.add(watch);
    scheduleMicrotask(() {
      if (!controller.isClosed) {
        controller.add(List.unmodifiable(_languages));
      }
    });
    return controller.stream;
  }

  @override
  Future<OutdatedResourceCounts> getOutdatedResourceCounts() async {
    return _outdatedCounts;
  }

  @override
  Stream<OutdatedResourceCounts> watchOutdatedResourceCounts() {
    outdatedWatchRequests++;
    late final _OutdatedWatch watch;
    final controller = StreamController<OutdatedResourceCounts>(
      sync: true,
      onCancel: () {
        _outdatedWatchers.remove(watch);
      },
    );
    watch = _OutdatedWatch(controller);
    _outdatedWatchers.add(watch);
    scheduleMicrotask(() {
      if (!controller.isClosed) controller.add(_outdatedCounts);
    });
    return controller.stream;
  }
}

class _SingleResourceWatch {
  const _SingleResourceWatch({required this.id, required this.controller});

  final String id;
  final StreamController<Resource?> controller;

  void emit(Resource? resource) {
    if (!controller.isClosed) controller.add(resource);
  }
}

class _PathResourceWatch {
  const _PathResourceWatch({required this.path, required this.controller});

  final List<PathMatcher> path;
  final StreamController<List<Resource>> controller;

  void emit(List<Resource> resources) {
    if (!controller.isClosed) controller.add(resources);
  }
}

class _ResourceWatch {
  const _ResourceWatch({
    required this.controller,
    required this.includeRemoved,
    required this.langCode,
  });

  final StreamController<List<Resource>> controller;
  final bool includeRemoved;
  final String? langCode;

  void emit(List<Resource> resources) {
    if (!controller.isClosed) controller.add(resources);
  }
}

class _OutdatedWatch {
  const _OutdatedWatch(this.controller);

  final StreamController<OutdatedResourceCounts> controller;
}

class _LanguageWatch {
  const _LanguageWatch(this.controller);

  final StreamController<List<ResourceLanguage>> controller;

  void emit(List<ResourceLanguage> languages) {
    if (!controller.isClosed) controller.add(languages);
  }
}
