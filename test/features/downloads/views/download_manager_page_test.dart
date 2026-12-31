import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/features/downloads/components/download_progress_dialog.dart';
import 'package:gbt/features/downloads/views/download_manager_page.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fixtures/fake_messenger_view_model.dart';
import '../../../fixtures/fake_resource_query_service.dart';
import '../../../fixtures/fake_resource_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeResourceQueryService repository;
  late FakeResourceService resourceService;
  late FakeMessengerViewModel messenger;

  setUp(() async {
    await getIt.reset();
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsRepository();
    await settings.init();
    repository = FakeResourceQueryService(
      resources: [
        Resource(
          id: 'spa',
          type: ResourceType.gloss,
          resourceName: 'Spanish Glosses',
          langCode: 'spa',
          installableDetails: InstallableDetails(
            serverState: ServerState.available,
            serverUpdatedAt: 'v1',
            sha256: 'sha',
            size: 1,
            url: 'https://example.com/spa',
            installState: InstallState.notInstalled,
          ),
        ),
      ],
      languages: [
        ResourceLanguage(
          code: 'spa',
          name: 'Spanish',
          textDirection: ResourceLanguageTextDirection.ltr,
        ),
      ],
    );
    resourceService = FakeResourceService();
    messenger = FakeMessengerViewModel();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<ResourceQueryService>(repository);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<MessengerViewModel>(messenger);
  });

  tearDown(() async {
    messenger.dispose();
    await getIt.reset();
  });

  testWidgets('navigateTo opens the page and disposes its view model', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () {
                unawaited(DownloadManagerPage.navigateTo(context));
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.downloads), findsOneWidget);
    expect(find.text(l10n.allLanguages), findsOneWidget);
    final glossesTitle = find.textContaining(l10n.glosses, findRichText: true);
    expect(glossesTitle, findsOneWidget);

    await tester.tap(glossesTitle);
    await tester.pumpAndSettle();
    expect(find.text('Spanish Glosses'), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<String?>));
    await tester.pumpAndSettle();
    expect(find.text('Spanish'), findsWidgets);
    await tester.tap(find.text('Spanish').last);
    await tester.pumpAndSettle();
    expect(find.text('Spanish'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(resourceService.refreshCalls, 1);

    final downloadGate = Completer<void>();
    resourceService.downloadGate = downloadGate;
    await tester.tap(find.byIcon(Icons.download));
    await tester.pumpAndSettle();
    expect(find.byType(DownloadProgressDialog), findsOneWidget);

    downloadGate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(DownloadProgressDialog), findsNothing);
    expect(resourceService.downloaded, [(type: ResourceType.gloss, id: 'spa')]);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text(l10n.downloads), findsNothing);

    expect(repository.languageWatcherCount, 0);
    for (final type in ResourceType.values) {
      expect(repository.resourceWatcherCount(type), 0);
    }
  });
}
