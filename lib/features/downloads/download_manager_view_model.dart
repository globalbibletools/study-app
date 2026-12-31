import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serialized_commands_mixin.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/domains/resources/cancel_token.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/features/downloads/resource_tree_node.dart';
import 'package:gbt/rxutils/subscription_mixin.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';

class DownloadManagerViewModel extends ChangeNotifier
    with SerializedCommandsMixin, SubscriptionMixin {
  final _settings = getIt<SettingsRepository>();
  final _resourceQueryService = getIt<ResourceQueryService>();
  final _resourceService = getIt<ResourceService>();
  final _messenger = getIt<MessengerViewModel>();

  final Map<ResourceType, List<Resource>> _resourcesByType = {
    for (final type in ResourceType.values) type: const [],
  };
  final Map<ResourceType, List<ResourceTreeNode>> _resourceTrees = {
    for (final type in ResourceType.values) type: const [],
  };
  final Set<(ResourceType, String)> _busyResources = {};

  List<ResourceLanguage> _languages = const [];
  List<ResourceLanguage> get languages => UnmodifiableListView(_languages);

  bool _isRefreshing = false;
  bool get isRefreshing => _isRefreshing;

  String? get selectedLang => _settings.downloadLang.value;

  DownloadManagerViewModel._();

  static Future<DownloadManagerViewModel> create() async {
    final viewModel = DownloadManagerViewModel._();
    try {
      await viewModel._load();
    } catch (_) {
      await viewModel.disposeAsync();
      rethrow;
    }
    return viewModel;
  }

  Future<void> _load() async {
    subscribeListenable(_settings.downloadLang, () {
      setState(() {
        for (final type in ResourceType.values) {
          _rebuildTree(type);
        }
      });
    });

    final languageStream = _resourceQueryService
        .watchLanguages()
        .asBroadcastStream(
          onCancel: (subscription) => unawaited(subscription.cancel()),
        );
    final languagesLoaded = deriveStream(
      languageStream,
      (languages) {
        setState(() {
          _languages = List.unmodifiable(languages);
        });
      },
      onError: (error, stackTrace) {
        log.error(
          'Failed to load resource languages',
          error: error,
          stackTrace: stackTrace,
        );
      },
    );
    subscribeStream(
      languageStream,
      (languages) {
        unawaited(
          run(() async {
            final selected = _settings.downloadLang.value;
            final missingSelected =
                languages.isNotEmpty &&
                selected != null &&
                !languages.any((language) => language.code == selected);
            if (!missingSelected) return;
            await _settings.downloadLang.set(null);
          }),
        );
      },
      onError: (error, stackTrace) {
        log.error(
          'Failed to load resource languages',
          error: error,
          stackTrace: stackTrace,
        );
      },
    );

    await Future.wait([
      languagesLoaded,
      for (final type in ResourceType.values)
        deriveStream(
          _resourceQueryService.watchResourcesByType(
            type,
            includeRemoved: false,
          ),
          (resources) {
            setState(() {
              _resourcesByType[type] = List.unmodifiable(resources);
              _rebuildTree(type);
            });
          },
          onError: (error, stackTrace) {
            log.error(
              'Failed to load ${type.name} resources',
              error: error,
              stackTrace: stackTrace,
            );
          },
        ),
    ]);
  }

  List<ResourceTreeNode> resourcesFor(ResourceType type) {
    return UnmodifiableListView(_resourceTrees[type] ?? const []);
  }

  bool isResourceBusy(ResourceType type, String id) {
    return _busyResources.contains((type, id));
  }

  Future<void> selectLanguage(String? code) {
    return run(() async {
      if (_settings.downloadLang.value == code) return;
      await _settings.downloadLang.set(code);
    });
  }

  Future<void> refresh() {
    if (!_isRefreshing) {
      setState(() => _isRefreshing = true);
    }
    return runCoalesced('refresh', () async {
      try {
        await _resourceService.refresh();
      } finally {
        setState(() => _isRefreshing = false);
      }
    });
  }

  Future<void> downloadResource(
    ResourceType resourceType,
    String id, {
    required ValueChanged<double> onProgress,
    required CancelToken cancelToken,
  }) async {
    final key = (resourceType, id);
    _setBusy(key, true);
    try {
      await run(() async {
        try {
          await _resourceService.downloadResource(
            resourceType,
            id,
            onProgress: onProgress,
            cancelToken: cancelToken,
          );
        } on DownloadCanceledException {
          // Cancelling is a user outcome, not an error.
        } catch (error) {
          _messenger.showError('Error: $error');
        }
      });
    } finally {
      _setBusy(key, false);
    }
  }

  Future<void> deleteResource(ResourceType resourceType, String id) async {
    final key = (resourceType, id);
    _setBusy(key, true);
    try {
      await run(() async {
        try {
          await _resourceService.deleteResource(resourceType, id);
        } catch (error) {
          _messenger.showError('Error: $error');
        }
      });
    } finally {
      _setBusy(key, false);
    }
  }

  void _rebuildTree(ResourceType type) {
    final langCode = _settings.downloadLang.value;
    final resources = _resourcesByType[type] ?? const [];
    final filtered = langCode == null
        ? resources
        : resources
              .where(
                (resource) =>
                    resource.langCode == null || resource.langCode == langCode,
              )
              .toList();
    _resourceTrees[type] = ResourceTreeNode.buildTree(filtered);
  }

  void _setBusy((ResourceType, String) key, bool busy) {
    if (_busyResources.contains(key) == busy) return;
    setState(() {
      if (busy) {
        _busyResources.add(key);
      } else {
        _busyResources.remove(key);
      }
    });
  }

  @override
  void disposeInputs() {
    disposeSubscriptions();
  }
}
