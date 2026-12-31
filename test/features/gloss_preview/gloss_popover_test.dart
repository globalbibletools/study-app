import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/domains/bible_core/gloss_query_service.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/features/gloss_preview/gloss_popover.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fixtures/fake_gloss_query_service.dart';
import '../../fixtures/fake_resource_query_service.dart';
import '../../fixtures/fake_resource_service.dart';

Widget _wrap() {
  return const MaterialApp(home: Scaffold(body: SizedBox.expand()));
}

Future<void> _show(
  WidgetTester tester, {
  String wordId = 'w1',
  bool acquire = false,
}) async {
  GlossPopover.show(
    context: tester.element(find.byType(Scaffold)),
    wordId: wordId,
    anchorPosition: const Offset(100, 100),
    acquire: acquire,
  );
  await tester.pump();
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsRepository settings;
  late FakeGlossQueryService glossQueryService;
  late FakeResourceService resourceService;
  late FakeResourceQueryService resourceQueryService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    settings = SettingsRepository();
    await settings.init();
    glossQueryService = FakeGlossQueryService()
      ..gloss = const Gloss(text: 'David', isAiGenerated: true);
    resourceService = FakeResourceService();
    resourceQueryService = FakeResourceQueryService();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<GlossQueryService>(glossQueryService);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<ResourceQueryService>(resourceQueryService);
  });

  tearDown(() async {
    GlossPopover.dismissActive();
    await getIt.reset();
  });

  testWidgets('defaults to no acquisition when the gloss is missing', (
    tester,
  ) async {
    glossQueryService.missing = true;
    await tester.pumpWidget(_wrap());

    await _show(tester);

    expect(find.text('David'), findsNothing);
    expect(resourceService.acquireCalls, 0);
  });

  testWidgets('acquires a missing gloss and retries once when opted in', (
    tester,
  ) async {
    glossQueryService.glosses['w1'] = const Gloss(
      text: 'created',
      isAiGenerated: true,
    );
    glossQueryService.isMissing = (langCode) =>
        !resourceService.acquiredIds.contains(langCode);
    await tester.pumpWidget(_wrap());

    await _show(tester, acquire: true);

    expect(resourceService.acquireCalls, 1);
    expect(resourceService.acquiredIds, ['eng']);
    expect(glossQueryService.glossWordIds, ['w1', 'w1']);
    expect(find.text('created'), findsOneWidget);
  });

  testWidgets('returns no popup when acquisition is declined', (tester) async {
    glossQueryService.missing = true;
    resourceService.acquireError = const ResourceAcquisitionDeclinedException(
      ResourceType.gloss,
      'eng',
    );
    await tester.pumpWidget(_wrap());

    await _show(tester, acquire: true);

    expect(find.text('David'), findsNothing);
    expect(resourceService.acquireCalls, 1);
    expect(glossQueryService.glossWordIds, ['w1']);
  });

  testWidgets('reuses the binding and refreshes direction on language change', (
    tester,
  ) async {
    resourceQueryService.textDirections.addAll({
      'eng': ResourceLanguageTextDirection.ltr,
      'spa': ResourceLanguageTextDirection.rtl,
    });
    await tester.pumpWidget(_wrap());

    await _show(tester);
    expect(
      tester.widget<Text>(find.text('David')).textDirection,
      TextDirection.ltr,
    );
    expect(resourceQueryService.textDirectionIds, ['eng']);

    GlossPopover.dismissActive();
    await tester.pump();
    await _show(tester);
    expect(resourceQueryService.textDirectionIds, ['eng']);

    GlossPopover.dismissActive();
    await tester.pump();
    settings.glossLang.set('spa');
    await tester.pumpAndSettle();
    expect(resourceQueryService.textDirectionIds, ['eng', 'spa']);

    await _show(tester);
    expect(
      tester.widget<Text>(find.text('David')).textDirection,
      TextDirection.rtl,
    );
    expect(glossQueryService.glossLangCodes, ['eng', 'eng', 'spa']);
  });
}
