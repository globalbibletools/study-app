import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/domains/resources/cancel_token.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/features/downloads/download_manager_view_model.dart';
import 'package:gbt/features/downloads/resource_tree_node.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/messaging/ephemeral_message.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fixtures/fake_messenger_view_model.dart';
import '../../fixtures/fake_resource_query_service.dart';
import '../../fixtures/fake_resource_service.dart';

Resource _resource(
  ResourceType type,
  String id, {
  String? langCode,
  String? name,
}) => Resource(
  id: id,
  type: type,
  resourceName: name ?? id,
  langCode: langCode,
  installableDetails: InstallableDetails(
    serverState: ServerState.available,
    serverUpdatedAt: 'v1',
    sha256: 'sha',
    size: 1,
    url: 'https://example.com/$id',
    installState: InstallState.notInstalled,
  ),
);

ResourceLanguage _language(String code, String name) => ResourceLanguage(
  code: code,
  name: name,
  textDirection: ResourceLanguageTextDirection.ltr,
);

List<String> _treeIds(List<ResourceTreeNode> nodes) => [
  for (final node in nodes) ...[node.id, ..._treeIds(node.children)],
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsRepository settings;
  late FakeResourceQueryService repository;
  late FakeResourceService resourceService;
  late FakeMessengerViewModel messenger;
  late DownloadManagerViewModel viewModel;

  setUp(() async {
    await getIt.reset();
    SharedPreferences.setMockInitialValues({});
    settings = SettingsRepository();
    await settings.init();
    repository = FakeResourceQueryService();
    resourceService = FakeResourceService();
    messenger = FakeMessengerViewModel();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<ResourceQueryService>(repository);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<MessengerViewModel>(messenger);
    viewModel = await DownloadManagerViewModel.create();
    await pumpEventQueue();
  });

  tearDown(() async {
    await viewModel.disposeAsync();
    messenger.dispose();
    await getIt.reset();
  });

  test('watches languages and resources', () async {
    expect(repository.languageWatchRequests, 1);
    expect(repository.languageWatcherCount, 1);
    expect(repository.resourceWatchRequests, [
      (type: ResourceType.gloss, includeRemoved: false, langCode: null),
      (type: ResourceType.bible, includeRemoved: false, langCode: null),
      (type: ResourceType.audio, includeRemoved: false, langCode: null),
    ]);

    repository.setLanguages([_language('spa', 'Spanish')]);
    await pumpEventQueue();

    expect(viewModel.languages.map((language) => language.code), ['spa']);
  });

  test('create waits for initial resource emissions', () async {
    await viewModel.disposeAsync();
    final gate = Completer<void>();
    repository.watchGate = gate;

    var completed = false;
    final pending = DownloadManagerViewModel.create().then((viewModel) {
      completed = true;
      return viewModel;
    });
    await pumpEventQueue();
    expect(completed, isFalse);

    gate.complete();
    viewModel = await pending;
    expect(completed, isTrue);
  });

  test('cancels subscriptions on dispose', () async {
    await viewModel.disposeAsync();
    await pumpEventQueue();

    expect(repository.languageWatcherCount, 0);
    for (final type in ResourceType.values) {
      expect(repository.resourceWatcherCount(type), 0);
    }
  });

  test('filters resource trees by selected language', () async {
    repository.setResources(ResourceType.gloss, [
      _resource(ResourceType.gloss, 'spa', langCode: 'spa'),
      _resource(ResourceType.gloss, 'fra', langCode: 'fra'),
      Resource(id: 'grp', type: ResourceType.gloss, resourceName: 'Group'),
    ]);
    await pumpEventQueue();

    expect(_treeIds(viewModel.resourcesFor(ResourceType.gloss)), [
      'spa',
      'fra',
      'grp',
    ]);

    await viewModel.selectLanguage('spa');

    expect(viewModel.selectedLang, 'spa');
    expect(settings.downloadLang.value, 'spa');
    expect(_treeIds(viewModel.resourcesFor(ResourceType.gloss)), [
      'spa',
      'grp',
    ]);

    await viewModel.selectLanguage(null);

    expect(viewModel.selectedLang, isNull);
    expect(_treeIds(viewModel.resourcesFor(ResourceType.gloss)), [
      'spa',
      'fra',
      'grp',
    ]);
  });

  test('updates resource trees reactively on repository emissions', () async {
    repository.setResources(ResourceType.gloss, [
      _resource(ResourceType.gloss, 'spa'),
    ]);
    await pumpEventQueue();
    expect(_treeIds(viewModel.resourcesFor(ResourceType.gloss)), ['spa']);

    var notifications = 0;
    viewModel.addListener(() => notifications++);
    repository.setResources(ResourceType.gloss, [
      _resource(ResourceType.gloss, 'fra'),
    ]);
    await pumpEventQueue();

    expect(_treeIds(viewModel.resourcesFor(ResourceType.gloss)), ['fra']);
    expect(notifications, greaterThan(0));
  });

  test(
    'clears missing selected language only when languages are non-empty',
    () async {
      await settings.downloadLang.set('fra');

      repository.setLanguages([]);
      await pumpEventQueue();
      expect(viewModel.selectedLang, 'fra');

      repository.setLanguages([_language('spa', 'Spanish')]);
      await pumpEventQueue();
      expect(viewModel.selectedLang, isNull);

      await settings.downloadLang.set('spa');
      repository.setLanguages([_language('spa', 'Spanish')]);
      await pumpEventQueue();
      expect(viewModel.selectedLang, 'spa');
    },
  );

  test('tracks refresh pending state without reloading streams', () async {
    repository.setLanguages([_language('spa', 'Spanish')]);
    await pumpEventQueue();
    final resourceRequests = repository.resourceWatchRequests.length;
    final languageRequests = repository.languageWatchRequests;

    final gate = Completer<void>();
    resourceService.refreshGate = gate;
    final first = viewModel.refresh();
    expect(viewModel.isRefreshing, isTrue);
    final second = viewModel.refresh();
    expect(resourceService.refreshCalls, 1);

    gate.complete();
    await Future.wait([first, second]);

    expect(viewModel.isRefreshing, isFalse);
    expect(resourceService.refreshCalls, 1);
    expect(repository.resourceWatchRequests.length, resourceRequests);
    expect(repository.languageWatchRequests, languageRequests);
  });

  test('tracks per-resource busy state for downloads and deletes', () async {
    final downloadGate = Completer<void>();
    resourceService.downloadGate = downloadGate;
    final progress = <double>[];
    final download = viewModel.downloadResource(
      ResourceType.gloss,
      'spa',
      onProgress: progress.add,
      cancelToken: CancelToken(),
    );

    expect(viewModel.isResourceBusy(ResourceType.gloss, 'spa'), isTrue);
    expect(viewModel.isResourceBusy(ResourceType.gloss, 'fra'), isFalse);

    downloadGate.complete();
    await download;

    expect(viewModel.isResourceBusy(ResourceType.gloss, 'spa'), isFalse);
    expect(resourceService.downloaded, [(type: ResourceType.gloss, id: 'spa')]);
    expect(progress, [0.5]);

    final deleteGate = Completer<void>();
    resourceService.deleteGate = deleteGate;
    final delete = viewModel.deleteResource(ResourceType.gloss, 'spa');

    expect(viewModel.isResourceBusy(ResourceType.gloss, 'spa'), isTrue);

    deleteGate.complete();
    await delete;

    expect(viewModel.isResourceBusy(ResourceType.gloss, 'spa'), isFalse);
    expect(resourceService.deleted, [(type: ResourceType.gloss, id: 'spa')]);
  });

  test('reports errors through messenger and ignores cancellation', () async {
    resourceService.downloadError = Exception('network down');
    await viewModel.downloadResource(
      ResourceType.gloss,
      'spa',
      onProgress: (_) {},
      cancelToken: CancelToken(),
    );

    expect(messenger.messages, hasLength(1));
    expect(messenger.messages.single.severity, MessageSeverity.error);
    expect(messenger.messages.single.text, contains('network down'));
    expect(viewModel.isResourceBusy(ResourceType.gloss, 'spa'), isFalse);

    resourceService.downloadError = DownloadCanceledException();
    await viewModel.downloadResource(
      ResourceType.gloss,
      'spa',
      onProgress: (_) {},
      cancelToken: CancelToken(),
    );
    expect(messenger.messages, hasLength(1));

    resourceService.deleteError = Exception('delete failed');
    await viewModel.deleteResource(ResourceType.gloss, 'spa');
    expect(messenger.messages, hasLength(2));
    expect(messenger.messages.last.text, contains('delete failed'));
  });
}
