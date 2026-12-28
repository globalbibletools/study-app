import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/domains/resources/cancel_token.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/app/navigation.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/features/downloads/resource_acquisition_ui.dart';
import 'package:gbt/ui/messaging/ephemeral_message.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:material_ui/material_ui.dart';

import '../../fixtures/fake_messenger_view_model.dart';

ResourceAcquisitionRequest _request({
  String? displayName = 'Spanish Glosses',
  int? sizeBytes = 2 * 1024 * 1024,
  required ResourceDownloadCallback download,
}) => ResourceAcquisitionRequest(
  type: ResourceType.gloss,
  id: 'spa',
  displayName: displayName,
  sizeBytes: sizeBytes,
  download: download,
);

Future<Future<ResourceAcquisitionOutcome>> _startUi(
  WidgetTester tester,
  ResourceAcquisitionRequest request,
) async {
  late Future<ResourceAcquisitionOutcome> result;
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: rootNavigatorKey,
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              result = showResourceAcquisitionUi(request);
            },
            child: const Text('acquire'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('acquire'));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeMessengerViewModel messenger;

  setUp(() async {
    await getIt.reset();
    messenger = FakeMessengerViewModel();
    getIt.registerSingleton<MessengerViewModel>(messenger);
  });

  tearDown(() async {
    messenger.dispose();
    await getIt.reset();
  });

  testWidgets('prompt shows resource name and size and decline returns', (
    tester,
  ) async {
    var downloadCalls = 0;
    final result = await _startUi(
      tester,
      _request(
        download: (progress, cancelToken) async {
          downloadCalls++;
        },
      ),
    );

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text('Download Spanish Glosses (2.0 MB)?'), findsOneWidget);

    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();

    expect(await result, ResourceAcquisitionOutcome.declined);
    expect(downloadCalls, 0);
    expect(messenger.messages, isEmpty);
  });

  testWidgets('accepting prompts the download and returns acquired', (
    tester,
  ) async {
    var downloadCalls = 0;
    final result = await _startUi(
      tester,
      _request(
        download: (progress, cancelToken) async {
          downloadCalls++;
          progress.value = 1.0;
        },
      ),
    );

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.tap(find.text(l10n.download));
    await tester.pumpAndSettle();

    expect(await result, ResourceAcquisitionOutcome.acquired);
    expect(downloadCalls, 1);
    expect(messenger.messages, isEmpty);
  });

  testWidgets('cancelling the progress dialog returns declined silently', (
    tester,
  ) async {
    final result = await _startUi(
      tester,
      _request(
        download: (progress, cancelToken) async {
          final completer = Completer<void>();
          cancelToken.addListener(() {
            if (!completer.isCompleted) {
              completer.completeError(DownloadCanceledException());
            }
          });
          await completer.future;
        },
      ),
    );

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.tap(find.text(l10n.download));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.close), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(await result, ResourceAcquisitionOutcome.declined);
    expect(messenger.messages, isEmpty);
  });

  testWidgets('failed download shows the error once and returns failed', (
    tester,
  ) async {
    final result = await _startUi(
      tester,
      _request(
        download: (progress, cancelToken) async {
          throw Exception('network down');
        },
      ),
    );

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.tap(find.text(l10n.download));
    await tester.pumpAndSettle();

    expect(await result, ResourceAcquisitionOutcome.failed);
    expect(messenger.messages, hasLength(1));
    expect(messenger.messages.single.severity, MessageSeverity.error);
    expect(messenger.messages.single.text, contains(l10n.downloadFailed));
    expect(messenger.messages.single.text, contains('network down'));
    messenger.dismissVisible();
  });
}
