import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/features/gloss_preview/gloss_preview.dart';
import 'package:gbt/features/gloss_preview/sparkle_icon.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fixtures/fake_gloss_repository.dart';
import '../../fixtures/fake_resource_query_service.dart';
import '../../fixtures/fake_resource_service.dart';

Widget _wrap(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsRepository settings;
  late FakeGlossRepository glossRepository;
  late FakeResourceService resourceService;
  late FakeResourceQueryService resourceQueryService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    settings = SettingsRepository();
    await settings.init();
    glossRepository = FakeGlossRepository()
      ..gloss = const Gloss(text: 'David', isAiGenerated: true);
    resourceService = FakeResourceService();
    resourceQueryService = FakeResourceQueryService();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<GlossRepository>(glossRepository);
    getIt.registerSingleton<ResourceService>(resourceService);
    getIt.registerSingleton<ResourceQueryService>(resourceQueryService);
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('renders AI gloss with sparkle icon and direction', (
    tester,
  ) async {
    resourceQueryService.textDirections.addAll({
      'eng': ResourceLanguageTextDirection.rtl,
    });

    await tester.pumpWidget(_wrap(const GlossPreview(wordId: 'w1')));
    await tester.pumpAndSettle();

    expect(find.text('David'), findsOneWidget);
    expect(find.byType(SparkleIconWidget), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('David')).textDirection,
      TextDirection.rtl,
    );
  });

  testWidgets('renders non-AI selectable gloss with translate icon', (
    tester,
  ) async {
    glossRepository.gloss = const Gloss(text: 'David', isAiGenerated: false);

    await tester.pumpWidget(
      _wrap(
        DefaultTextStyle(
          style: const TextStyle(fontSize: 20),
          child: const GlossPreview(wordId: 'w1', selectable: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.translate), findsOneWidget);
    expect(find.byType(SparkleIconWidget), findsNothing);
    final selectable = tester.widget<SelectableText>(
      find.byType(SelectableText),
    );
    expect(selectable.data, 'David');
    expect(selectable.style?.fontSize, 20);
    expect(selectable.textAlign, TextAlign.left);
  });

  testWidgets('uses only the font size override from textStyle', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        DefaultTextStyle(
          style: const TextStyle(fontSize: 10, color: Colors.red),
          child: const GlossPreview(
            wordId: 'w1',
            textStyle: TextStyle(fontSize: 18, color: Colors.blue),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final text = tester.widget<Text>(find.text('David'));
    expect(text.style?.fontSize, 18);
    expect(text.style?.color, Colors.red);
  });

  testWidgets('shows no gloss and does not acquire when missing', (
    tester,
  ) async {
    glossRepository.missing = true;

    await tester.pumpWidget(_wrap(const GlossPreview(wordId: 'w1')));
    await tester.pumpAndSettle();

    expect(find.byType(Text), findsNothing);
    expect(resourceService.acquireCalls, 0);
  });

  testWidgets('caches direction and refreshes when gloss language changes', (
    tester,
  ) async {
    glossRepository.glosses['w1'] = const Gloss(
      text: 'David',
      isAiGenerated: false,
    );
    resourceQueryService.textDirections.addAll({
      'eng': ResourceLanguageTextDirection.ltr,
      'spa': ResourceLanguageTextDirection.rtl,
    });

    await tester.pumpWidget(_wrap(const GlossPreview(wordId: 'w1')));
    await tester.pumpAndSettle();
    expect(resourceQueryService.textDirectionIds, ['eng']);

    settings.glossLang.set('spa');
    await tester.pumpAndSettle();

    expect(glossRepository.glossLangCodes, ['eng', 'spa']);
    expect(resourceQueryService.textDirectionIds, ['eng', 'spa']);
    expect(
      tester.widget<Text>(find.text('David')).textDirection,
      TextDirection.rtl,
    );
  });
}
