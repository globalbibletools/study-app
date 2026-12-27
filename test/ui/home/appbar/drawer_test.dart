import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/home/appbar/drawer.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fixtures/fake_resource_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeResourceRepository repository;

  setUp(() async {
    await getIt.reset();
    repository = FakeResourceRepository();
    getIt.registerSingleton<ResourceRepository>(repository);
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('downloads badge follows outdated resource counts', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: AppDrawer()),
      ),
    );
    await tester.pump();

    final badgeFinder = find.byType(Badge);
    expect(tester.widget<Badge>(badgeFinder).isLabelVisible, isFalse);

    repository.setOutdatedCounts(
      const OutdatedResourceCounts(total: 2, byType: {ResourceType.gloss: 2}),
    );
    await tester.pump();

    final badge = tester.widget<Badge>(badgeFinder);
    expect(badge.isLabelVisible, isTrue);
    expect((badge.label as Text).data, '2');
    expect(repository.outdatedWatchRequests, 1);
  });
}
