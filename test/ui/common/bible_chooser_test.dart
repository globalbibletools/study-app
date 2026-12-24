import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/common/bible_chooser.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:material_ui/material_ui.dart';

class _RecordingSettings extends UserSettings {
  _RecordingSettings(this.currentBible);

  @override
  String currentBible;

  final List<String> bibleWrites = [];

  @override
  Future<void> setCurrentBible(String bibleId) async {
    bibleWrites.add(bibleId);
    currentBible = bibleId;
  }
}

class _FakeResourceService implements ResourceService {
  _FakeResourceService({required this.resources, Set<String>? available})
    : available = available ?? {};

  final List<Resource> resources;
  Set<String> available;
  Object? acquireError;
  Completer<void>? acquireGate;
  final List<String> acquisitions = [];
  final List<bool> respectDeclineCacheCalls = [];

  @override
  Future<List<Resource>> getResourcesByType(
    ResourceType resourceType, {
    bool includeRemoved = true,
    String? langCode,
  }) async {
    return resources.where((r) => r.type == resourceType).toList();
  }

  @override
  Future<bool> resourceExists(ResourceType resourceType, String id) async {
    return available.contains('${resourceType.name}:$id');
  }

  @override
  Future<void> acquireResource(
    ResourceType type,
    String id, {
    bool respectDeclineCache = true,
  }) async {
    final key = '${type.name}:$id';
    acquisitions.add(key);
    respectDeclineCacheCalls.add(respectDeclineCache);
    if (available.contains(key)) return;
    if (acquireGate != null) await acquireGate!.future;
    if (acquireError != null) throw acquireError!;
    available.add(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingMessenger extends MessengerViewModel {
  final List<String> errors = [];

  @override
  String showError(String text) {
    errors.add(text);
    return 'error';
  }
}

Future<void> _pumpChooser(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              chooseBible(context);
            },
            child: const Text('Open chooser'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open chooser'));
  await tester.pumpAndSettle();
}

Future<void> _selectBible(WidgetTester tester, String name) async {
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _RecordingSettings settings;
  late _FakeResourceService resourceService;
  late _RecordingMessenger messenger;

  final resources = [
    Resource(id: 'eng_bsb', type: ResourceType.bible, resourceName: 'BSB'),
    Resource(id: 'spa_blm', type: ResourceType.bible, resourceName: 'Spanish'),
  ];

  setUp(() async {
    await getIt.reset();
    settings = _RecordingSettings('eng_bsb');
    resourceService = _FakeResourceService(resources: resources);
    messenger = _RecordingMessenger();
    getIt.registerSingleton<UserSettings>(settings);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<MessengerViewModel>(messenger);
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('commits the selected bible after the resource is available', (
    tester,
  ) async {
    resourceService.available = {'bible:spa_blm'};

    await _pumpChooser(tester);
    await _selectBible(tester, 'Spanish');

    expect(settings.bibleWrites, ['spa_blm']);
    expect(settings.currentBible, 'spa_blm');
    expect(resourceService.respectDeclineCacheCalls, [false]);
  });

  testWidgets('declining the download leaves the previous bible untouched', (
    tester,
  ) async {
    resourceService.acquireError = const ResourceAcquisitionDeclinedException(
      ResourceType.bible,
      'spa_blm',
    );

    await _pumpChooser(tester);
    await _selectBible(tester, 'Spanish');

    expect(settings.bibleWrites, isEmpty);
    expect(settings.currentBible, 'eng_bsb');
    expect(messenger.errors, isEmpty);
  });

  testWidgets('download failure leaves the previous bible untouched', (
    tester,
  ) async {
    resourceService.acquireError = const ResourceAcquisitionFailedException(
      ResourceType.bible,
      'spa_blm',
    );

    await _pumpChooser(tester);
    await _selectBible(tester, 'Spanish');

    expect(settings.bibleWrites, isEmpty);
    expect(settings.currentBible, 'eng_bsb');
    expect(messenger.errors, isEmpty);
  });

  testWidgets('does not write the setting while the download is in progress', (
    tester,
  ) async {
    resourceService.acquireGate = Completer<void>();

    await _pumpChooser(tester);
    await _selectBible(tester, 'Spanish');

    expect(resourceService.acquisitions, ['bible:spa_blm']);
    expect(settings.bibleWrites, isEmpty);
    expect(settings.currentBible, 'eng_bsb');

    resourceService.acquireGate!.complete();
    await tester.pumpAndSettle();

    expect(settings.bibleWrites, ['spa_blm']);
    expect(settings.currentBible, 'spa_blm');
  });

  testWidgets('reselecting the same bible produces no settings change', (
    tester,
  ) async {
    resourceService.available = {'bible:eng_bsb'};

    await _pumpChooser(tester);
    await _selectBible(tester, 'BSB');

    expect(settings.bibleWrites, isEmpty);
    expect(settings.currentBible, 'eng_bsb');
  });

  testWidgets(
    'reselecting the same missing bible produces no settings change',
    (tester) async {
      settings.currentBible = 'spa_blm';
      resourceService.acquireError = const ResourceAcquisitionDeclinedException(
        ResourceType.bible,
        'spa_blm',
      );

      await _pumpChooser(tester);
      await _selectBible(tester, 'Spanish');

      expect(settings.bibleWrites, isEmpty);
      expect(settings.currentBible, 'spa_blm');
    },
  );
}
