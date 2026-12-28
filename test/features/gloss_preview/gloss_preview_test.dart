import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/features/gloss_preview/gloss_preview.dart';
import 'package:gbt/features/gloss_preview/sparkle_icon.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fixtures/fake_gloss_repository.dart';
import '../../fixtures/fake_resource_service.dart';

Widget _wrap(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SettingsRepository settings;
  late FakeGlossRepository glossRepository;
  late FakeResourceService resourceService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    settings = SettingsRepository();
    await settings.init();
    glossRepository = FakeGlossRepository()
      ..gloss = const Gloss(text: 'David', isAiGenerated: true);
    resourceService = FakeResourceService();
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<GlossRepository>(glossRepository);
    getIt.registerSingleton<ResourceService>(resourceService);
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('renders AI gloss with sparkle icon and direction', (
    tester,
  ) async {
    resourceService.textDirections.addAll({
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

  testWidgets('acquires a missing gloss and retries once when requested', (
    tester,
  ) async {
    glossRepository.glosses['w1'] = const Gloss(
      text: 'created',
      isAiGenerated: true,
    );
    glossRepository.isMissing = (langCode) =>
        !resourceService.acquiredIds.contains(langCode);

    await tester.pumpWidget(
      _wrap(const GlossPreview(wordId: 'w1', acquire: true)),
    );
    await tester.pumpAndSettle();

    expect(resourceService.acquireCalls, 1);
    expect(resourceService.acquiredIds, ['eng']);
    expect(glossRepository.glossWordIds, ['w1', 'w1']);
    expect(find.text('created'), findsOneWidget);
  });

  testWidgets('returns no gloss when acquisition is declined', (tester) async {
    glossRepository.missing = true;
    resourceService.acquireError = const ResourceAcquisitionDeclinedException(
      ResourceType.gloss,
      'eng',
    );

    await tester.pumpWidget(
      _wrap(const GlossPreview(wordId: 'w1', acquire: true)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Text), findsNothing);
    expect(resourceService.acquireCalls, 1);
    expect(glossRepository.glossWordIds, ['w1']);
  });

  testWidgets('caches direction and refreshes when gloss language changes', (
    tester,
  ) async {
    glossRepository.glosses['w1'] = const Gloss(
      text: 'David',
      isAiGenerated: false,
    );
    resourceService.textDirections.addAll({
      'eng': ResourceLanguageTextDirection.ltr,
      'spa': ResourceLanguageTextDirection.rtl,
    });

    await tester.pumpWidget(_wrap(const GlossPreview(wordId: 'w1')));
    await tester.pumpAndSettle();
    expect(resourceService.textDirectionIds, ['eng']);

    settings.glossLang.set('spa');
    await tester.pumpAndSettle();

    expect(glossRepository.glossLangCodes, ['eng', 'spa']);
    expect(resourceService.textDirectionIds, ['eng', 'spa']);
    expect(
      tester.widget<Text>(find.text('David')).textDirection,
      TextDirection.rtl,
    );
  });
}
