import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/services/download/cancel_token.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/common/resource_ui_helper.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:gbt/ui/settings/section_gloss_language.dart';
import 'package:material_ui/material_ui.dart';

class _RecordingSettings extends UserSettings {
  _RecordingSettings(this.glossLang);

  @override
  String glossLang;

  final List<String> glossWrites = [];

  @override
  Future<void> setGlossLang(String code) async {
    glossWrites.add(code);
    glossLang = code;
  }
}

class _FakeResourceService implements ResourceService {
  _FakeResourceService({
    required this.resources,
    Set<String>? available,
    Set<String>? failing,
  }) : available = available ?? {},
       failing = failing ?? {};

  final List<Resource> resources;
  Set<String> available;
  Set<String> failing;
  final List<String> downloads = [];
  Completer<void>? downloadGate;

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
  Future<void> downloadResource(
    ResourceType resourceType,
    String id, {
    ValueChanged<double>? onProgress,
    required CancelToken cancelToken,
  }) async {
    downloads.add(id);
    if (downloadGate != null) await downloadGate!.future;
    if (failing.contains('${resourceType.name}:$id')) {
      throw Exception('download failed');
    }
    available.add('${resourceType.name}:$id');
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

Future<void> _pumpSection(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: GlossLanguageSection()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _selectGloss(WidgetTester tester, String name) async {
  await tester.tap(find.text('Gloss Language'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(SimpleDialogOption, name));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _RecordingSettings settings;
  late _FakeResourceService resourceService;
  late _RecordingMessenger messenger;

  final resources = [
    Resource(id: 'eng', type: ResourceType.gloss, resourceName: 'English'),
    Resource(id: 'spa', type: ResourceType.gloss, resourceName: 'Spanish'),
  ];

  setUp(() async {
    await getIt.reset();
    ResourceDownloadPromptDialog.resetDeclineTracking();
    settings = _RecordingSettings('eng');
    resourceService = _FakeResourceService(resources: resources);
    messenger = _RecordingMessenger();
    getIt.registerSingleton<UserSettings>(settings);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<MessengerViewModel>(messenger);
  });

  tearDown(() async {
    ResourceDownloadPromptDialog.resetDeclineTracking();
    await getIt.reset();
  });

  testWidgets('commits the gloss language after the resource is available', (
    tester,
  ) async {
    resourceService.available = {'gloss:spa'};

    await _pumpSection(tester);
    await _selectGloss(tester, 'Spanish');

    expect(settings.glossWrites, ['spa']);
    expect(settings.glossLang, 'spa');
  });

  testWidgets('cancelling the download leaves the previous gloss language', (
    tester,
  ) async {
    await _pumpSection(tester);
    await _selectGloss(tester, 'Spanish');

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();

    expect(settings.glossWrites, isEmpty);
    expect(settings.glossLang, 'eng');
  });

  testWidgets('download failure leaves the previous gloss language', (
    tester,
  ) async {
    resourceService.failing = {'gloss:spa'};

    await _pumpSection(tester);
    await _selectGloss(tester, 'Spanish');

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.tap(find.text(l10n.download));
    await tester.pumpAndSettle();

    expect(messenger.errors, hasLength(1));
    expect(settings.glossWrites, isEmpty);
    expect(settings.glossLang, 'eng');
  });

  testWidgets('does not write the setting while the download is in progress', (
    tester,
  ) async {
    resourceService.downloadGate = Completer<void>();

    await _pumpSection(tester);
    await _selectGloss(tester, 'Spanish');

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.tap(find.text(l10n.download));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(resourceService.downloads, ['spa']);
    expect(settings.glossWrites, isEmpty);
    expect(settings.glossLang, 'eng');

    resourceService.downloadGate!.complete();
    await tester.pumpAndSettle();

    expect(settings.glossWrites, ['spa']);
    expect(settings.glossLang, 'spa');
  });

  testWidgets(
    'reselecting the same gloss language produces no settings change',
    (tester) async {
      await _pumpSection(tester);
      await _selectGloss(tester, 'English');

      expect(settings.glossWrites, isEmpty);
      expect(settings.glossLang, 'eng');
    },
  );
}
