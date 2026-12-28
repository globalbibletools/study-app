import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/resources/cancel_token.dart';
import 'package:gbt/domains/resources/download_service.dart';
import 'package:gbt/domains/resources/remote_asset_service.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';

class _FakeDownloadService implements DownloadService {
  final List<Resource> resources = [];
  int downloadCalls = 0;
  Object? downloadError;
  String downloadedContent = 'fake resource';

  Map<String, dynamic> _toJson(Resource resource) {
    final details = resource.installableDetails!;
    return {
      'id': resource.id,
      'updatedAt': details.serverUpdatedAt,
      'sha256': details.sha256,
      'size': details.size,
      'url': details.url,
      'resourceName': resource.resourceName,
      'creatorName': resource.creatorName,
      'langCode': resource.langCode,
    };
  }

  @override
  Future<List<T>> getJsonl<T>(
    String url, {
    required T Function(Map<String, dynamic> json) convert,
  }) async {
    if (!url.contains('/manifest.jsonl')) return [];
    return [
      for (final resource in resources)
        if (url.contains('${_manifestSegment(resource.type)}/v1/'))
          convert(_toJson(resource)),
    ];
  }

  @override
  Future<void> downloadZip({
    required String url,
    required String localPath,
    ValueChanged<double>? onProgress,
    CancelToken? cancelToken,
    DownloadReplaceFile? replaceFile,
  }) async {
    downloadCalls++;
    if (cancelToken?.isCancelled ?? false) throw DownloadCanceledException();
    if (downloadError != null) throw downloadError!;
    onProgress?.call(1.0);
    final file = File(localPath);
    await file.parent.create(recursive: true);
    Future<void> replace() async {
      await file.writeAsString(downloadedContent);
    }

    if (replaceFile != null) {
      await replaceFile(replace);
    } else {
      await replace();
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

String _manifestSegment(ResourceType type) => switch (type) {
  ResourceType.gloss => 'glosses',
  ResourceType.bible => 'bibles',
  ResourceType.audio => 'audio',
};

Resource _resource(ResourceType type, String id, String name, int size) =>
    Resource(
      id: id,
      type: type,
      resourceName: name,
      installableDetails: InstallableDetails(
        serverState: ServerState.available,
        serverUpdatedAt: '2026-01-01',
        sha256: 'abc',
        size: size,
        url: 'https://example.com/$id',
        installState: InstallState.notInstalled,
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late _FakeDownloadService downloadService;
  late ResourceService service;
  late DateTime now;
  late ResourceAcquisitionOutcome uiOutcome;
  Completer<ResourceAcquisitionOutcome>? uiGate;
  Completer<void>? uiCalled;
  late int uiCalls;
  late ResourceAcquisitionRequest? lastRequest;
  bool downloadInUi = true;

  Future<void> withTestClock(Future<void> Function() body) {
    return withClock(Clock(() => now), body);
  }

  Future<ResourceAcquisitionOutcome> fakeUi(
    ResourceAcquisitionRequest request,
  ) async {
    uiCalls++;
    if (uiCalled != null && !uiCalled!.isCompleted) uiCalled!.complete();
    lastRequest = request;
    final outcome = uiGate != null ? await uiGate!.future : uiOutcome;
    uiGate = null;
    if (outcome == ResourceAcquisitionOutcome.acquired && downloadInUi) {
      await request.download(ValueNotifier<double>(0.0), CancelToken());
    }
    return outcome;
  }

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async {
            if (call.method == 'getApplicationDocumentsDirectory') {
              return tempDir.path;
            }
            return null;
          },
        );
    tempDir = await Directory.systemTemp.createTemp('resource_acq_test_');
    await getIt.reset();
    downloadService = _FakeDownloadService();
    getIt.registerSingleton<DownloadService>(downloadService);
    getIt.registerSingleton<RemoteAssetService>(RemoteAssetService());
    getIt.registerSingleton<ResourceRepository>(ResourceRepository.inMemory());
    now = DateTime(2026, 12, 23, 12);
    uiOutcome = ResourceAcquisitionOutcome.acquired;
    uiGate = null;
    uiCalled = null;
    uiCalls = 0;
    lastRequest = null;
    downloadInUi = true;
    service = ResourceService(acquisitionUi: fakeUi);
    downloadService.resources.addAll([
      _resource(ResourceType.gloss, 'spa', 'Spanish Glosses', 2 * 1024 * 1024),
      _resource(ResourceType.gloss, 'fra', 'French Glosses', 1024 * 1024),
      _resource(ResourceType.bible, 'eng_bsb', 'Berean Bible', 5 * 1024 * 1024),
    ]);
    await service.refreshResources();
  });

  tearDown(() async {
    await getIt.reset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'returns resource language text direction and defaults to ltr',
    () async {
      final repository = getIt<ResourceRepository>();
      await repository.unitOfWork((uow) async {
        await uow.replaceLanguagesFromManifest([
          ResourceLanguage(
            code: 'spa',
            name: 'Spanish',
            textDirection: ResourceLanguageTextDirection.rtl,
          ),
        ]);
        await uow.replaceResourcesFromManifest(ResourceType.gloss, [
          Resource(
            id: 'spa',
            type: ResourceType.gloss,
            resourceName: 'Spanish Glosses',
            langCode: 'spa',
            installableDetails: InstallableDetails(
              serverState: ServerState.available,
              serverUpdatedAt: '2026-01-01',
              sha256: 'abc',
              size: 100,
              url: 'https://example.com/spa',
              installState: InstallState.notInstalled,
            ),
          ),
        ]);
      });

      expect(
        await service.getTextDirection(ResourceType.gloss, 'spa'),
        ResourceLanguageTextDirection.rtl,
      );
      expect(
        await service.getTextDirection(ResourceType.gloss, 'unknown'),
        ResourceLanguageTextDirection.ltr,
      );
    },
  );

  test('acquires from the catalog and prompts with manifest details', () async {
    await service.acquireResource(ResourceType.gloss, 'spa');

    expect(uiCalls, 1);
    expect(downloadService.downloadCalls, 1);
    expect(lastRequest!.displayName, 'Spanish Glosses');
    expect(lastRequest!.sizeBytes, 2 * 1024 * 1024);
    expect(await service.resourceExists(ResourceType.gloss, 'spa'), isTrue);

    await service.acquireResource(ResourceType.gloss, 'spa');
    expect(uiCalls, 1);
  });

  test('unknown resource fails without prompting', () async {
    await expectLater(
      service.acquireResource(ResourceType.gloss, 'unknown'),
      throwsA(isA<ResourceAcquisitionFailedException>()),
    );

    expect(uiCalls, 0);
    expect(downloadService.downloadCalls, 0);
  });

  test('declines are cached for one hour keyed by type and id', () async {
    await withTestClock(() async {
      uiOutcome = ResourceAcquisitionOutcome.declined;

      await expectLater(
        service.acquireResource(ResourceType.gloss, 'spa'),
        throwsA(isA<ResourceAcquisitionDeclinedException>()),
      );
      expect(uiCalls, 1);

      now = now.add(const Duration(minutes: 59));
      await expectLater(
        service.acquireResource(ResourceType.gloss, 'spa'),
        throwsA(isA<ResourceAcquisitionDeclinedException>()),
      );
      expect(uiCalls, 1);

      await expectLater(
        service.acquireResource(ResourceType.gloss, 'fra'),
        throwsA(isA<ResourceAcquisitionDeclinedException>()),
      );
      expect(uiCalls, 2);

      now = now.add(const Duration(minutes: 1));
      await expectLater(
        service.acquireResource(ResourceType.gloss, 'spa'),
        throwsA(isA<ResourceAcquisitionDeclinedException>()),
      );
      expect(uiCalls, 3);
    });
  });

  test('every resource type is cached and callers can opt out', () async {
    await withTestClock(() async {
      uiOutcome = ResourceAcquisitionOutcome.declined;

      await expectLater(
        service.acquireResource(ResourceType.bible, 'eng_bsb'),
        throwsA(isA<ResourceAcquisitionDeclinedException>()),
      );
      expect(uiCalls, 1);

      await expectLater(
        service.acquireResource(ResourceType.bible, 'eng_bsb'),
        throwsA(isA<ResourceAcquisitionDeclinedException>()),
      );
      expect(uiCalls, 1);

      uiOutcome = ResourceAcquisitionOutcome.acquired;
      await service.acquireResource(
        ResourceType.bible,
        'eng_bsb',
        respectDeclineCache: false,
      );
      expect(uiCalls, 2);
      expect(downloadService.downloadCalls, 1);
      expect(
        await service.resourceExists(ResourceType.bible, 'eng_bsb'),
        isTrue,
      );
    });
  });

  test('failed downloads are not cached', () async {
    uiOutcome = ResourceAcquisitionOutcome.failed;

    await expectLater(
      service.acquireResource(ResourceType.gloss, 'spa'),
      throwsA(isA<ResourceAcquisitionFailedException>()),
    );
    expect(uiCalls, 1);

    uiOutcome = ResourceAcquisitionOutcome.acquired;
    await service.acquireResource(ResourceType.gloss, 'spa');
    expect(uiCalls, 2);
    expect(downloadService.downloadCalls, 1);
  });

  test('concurrent acquisitions share one in-flight future', () async {
    uiGate = Completer<ResourceAcquisitionOutcome>();
    uiCalled = Completer<void>();

    final first = service.acquireResource(ResourceType.gloss, 'spa');
    final second = service.acquireResource(ResourceType.gloss, 'spa');
    await uiCalled!.future;

    expect(uiCalls, 1);
    expect(downloadService.downloadCalls, 0);

    uiGate!.complete(ResourceAcquisitionOutcome.acquired);
    await Future.wait([first, second]);

    expect(uiCalls, 1);
    expect(downloadService.downloadCalls, 1);
    await service.acquireResource(ResourceType.gloss, 'spa');
    expect(uiCalls, 1);
  });

  test('notifies registered handles before deleting a resource file', () async {
    await service.acquireResource(ResourceType.gloss, 'spa');
    var fileExistedDuringRelease = false;
    final handle = await service.getResourceHandle(
      ResourceType.gloss,
      'spa',
      onChange: (changedHandle) async {
        fileExistedDuringRelease = await File(changedHandle.path).exists();
        changedHandle.close();
      },
    );

    await service.deleteResource(ResourceType.gloss, 'spa');

    expect(fileExistedDuringRelease, isTrue);
    expect(await File(handle.path).exists(), isFalse);
    expect(await service.resourceExists(ResourceType.gloss, 'spa'), isFalse);
  });

  test('closed handles are not notified', () async {
    await service.acquireResource(ResourceType.gloss, 'spa');
    var notified = false;
    final handle = await service.getResourceHandle(
      ResourceType.gloss,
      'spa',
      onChange: (_) async {
        notified = true;
      },
    );
    handle.close();

    await service.deleteResource(ResourceType.gloss, 'spa');

    expect(notified, isFalse);
  });

  test('notifies handles before replacing a resource file', () async {
    await service.acquireResource(ResourceType.gloss, 'spa');
    String? contentDuringRelease;
    final handle = await service.getResourceHandle(
      ResourceType.gloss,
      'spa',
      onChange: (changedHandle) async {
        contentDuringRelease = await File(changedHandle.path).readAsString();
        changedHandle.close();
      },
    );
    downloadService.downloadedContent = 'updated resource';

    await service.downloadResource(
      ResourceType.gloss,
      'spa',
      cancelToken: CancelToken(),
    );

    expect(contentDuringRelease, 'fake resource');
    expect(await File(handle.path).readAsString(), 'updated resource');
  });

  test('callback failures are logged and do not block deletion', () async {
    await service.acquireResource(ResourceType.gloss, 'spa');
    final handle = await service.getResourceHandle(
      ResourceType.gloss,
      'spa',
      onChange: (_) async {
        throw StateError('release failed');
      },
    );

    await service.deleteResource(ResourceType.gloss, 'spa');

    expect(await File(handle.path).exists(), isFalse);
  });

  test('timing out a handle callback aborts deletion', () async {
    final shortService = ResourceService(
      acquisitionUi: fakeUi,
      fileHolderReleaseTimeout: const Duration(milliseconds: 20),
    );
    await shortService.refreshResources();
    await shortService.acquireResource(ResourceType.gloss, 'spa');
    final never = Completer<void>();
    final handle = await shortService.getResourceHandle(
      ResourceType.gloss,
      'spa',
      onChange: (_) => never.future,
    );

    await expectLater(
      shortService.deleteResource(ResourceType.gloss, 'spa'),
      throwsA(isA<ResourceInUseException>()),
    );

    expect(await File(handle.path).exists(), isTrue);
    expect(
      await shortService.resourceExists(ResourceType.gloss, 'spa'),
      isTrue,
    );
  });
}
