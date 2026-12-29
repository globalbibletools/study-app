import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/settings/setting.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/ui/section_font_size.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _Target { hebrew, greek, bible, lexicon }

class _RecordingSettings extends SettingsRepository {
  _RecordingSettings() {
    _hebrew = _recording(hebrewWrites);
    _greek = _recording(greekWrites);
    _bible = _recording(bibleWrites);
    _lexicon = _recording(lexiconWrites);
  }

  Setting<double> _recording(List<double> writes) {
    return Setting(
      1.0,
      defaultValue: 1.0,
      normalize: SettingsRepository.normalizeFontScale,
      persist: (value) async {
        if (value != null) writes.add(value);
      },
    );
  }

  late final Setting<double> _hebrew;
  late final Setting<double> _greek;
  late final Setting<double> _bible;
  late final Setting<double> _lexicon;

  @override
  Setting<double> get hebrewFontScale => _hebrew;

  @override
  Setting<double> get greekFontScale => _greek;

  @override
  Setting<double> get bibleFontScale => _bible;

  @override
  Setting<double> get wordDetailsFontScale => _lexicon;

  final List<double> hebrewWrites = [];
  final List<double> greekWrites = [];
  final List<double> bibleWrites = [];
  final List<double> lexiconWrites = [];

  Setting<double> settingFor(_Target target) => switch (target) {
    _Target.hebrew => _hebrew,
    _Target.greek => _greek,
    _Target.bible => _bible,
    _Target.lexicon => _lexicon,
  };

  List<double> writesFor(_Target target) => switch (target) {
    _Target.hebrew => hebrewWrites,
    _Target.greek => greekWrites,
    _Target.bible => bibleWrites,
    _Target.lexicon => lexiconWrites,
  };
}

const _cases = [
  (
    label: 'Hebrew',
    preview: 'דָּבָר',
    baseFontSize: 20.0,
    target: _Target.hebrew,
  ),
  (label: 'Greek', preview: 'λόγος', baseFontSize: 20.0, target: _Target.greek),
  (
    label: 'Second panel',
    preview: 'Word',
    baseFontSize: 20.0,
    target: _Target.bible,
  ),
  (
    label: 'Lexicon',
    preview: 'Word',
    baseFontSize: 14.0,
    target: _Target.lexicon,
  ),
];

Future<void> _pumpSection(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: FontSizeSection()),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Text size'));
  await tester.pumpAndSettle();
}

Future<void> _openDialog(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
  expect(find.byType(Slider), findsOneWidget);
}

Future<void> _setSlider(WidgetTester tester, double value) async {
  tester.widget<Slider>(find.byType(Slider)).onChanged!(value);
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _RecordingSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    settings = _RecordingSettings();
    await settings.init();
    getIt.registerSingleton<SettingsRepository>(settings);
  });

  tearDown(() async {
    await getIt.reset();
  });

  test('formats scale values with one decimal', () {
    expect(formatFontScale(0.8), '0.8x');
    expect(formatFontScale(0.9), '0.9x');
    expect(formatFontScale(1.0), '1.0x');
    expect(formatFontScale(1.1), '1.1x');
    expect(formatFontScale(1.2), '1.2x');
    expect(formatFontScale(1.3), '1.3x');
    expect(formatFontScale(1.4), '1.4x');
    expect(formatFontScale(1.5), '1.5x');
  });

  for (final entry in _cases) {
    testWidgets('${entry.label} commits once on save', (tester) async {
      await _pumpSection(tester);
      expect(find.text('1.0x'), findsNWidgets(4));

      await _openDialog(tester, entry.label);
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.min, SettingsRepository.minFontScale);
      expect(slider.max, SettingsRepository.maxFontScale);
      expect(slider.divisions, SettingsRepository.fontScaleDivisions);
      expect(slider.value, 1.0);
      expect(slider.label, '1.0x');

      await _setSlider(tester, 1.2);
      await _setSlider(tester, 1.5);
      await _setSlider(tester, 1.4);

      final preview = tester.widget<Text>(find.text(entry.preview));
      expect(preview.style?.fontSize, entry.baseFontSize * 1.4);
      expect(settings.writesFor(entry.target), isEmpty);
      expect(settings.settingFor(entry.target).value, 1.0);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.byType(Slider), findsNothing);
      expect(settings.writesFor(entry.target), [1.4]);
      expect(settings.settingFor(entry.target).value, 1.4);
      expect(find.text('1.4x'), findsOneWidget);
      expect(find.text('1.0x'), findsNWidgets(3));
      for (final other in _Target.values.where((t) => t != entry.target)) {
        expect(settings.writesFor(other), isEmpty);
      }
    });
  }

  testWidgets('dialog slider labels and preview use the dialog value', (
    tester,
  ) async {
    await _pumpSection(tester);
    await _openDialog(tester, 'Greek');

    await _setSlider(tester, 1.1);

    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.value, 1.1);
    expect(slider.label, '1.1x');
    expect(tester.widget<Text>(find.text('λόγος')).style?.fontSize, 22.0);

    await _setSlider(tester, 1.4);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 1.4);
    expect(tester.widget<Slider>(find.byType(Slider)).label, '1.4x');
    expect(tester.widget<Text>(find.text('λόγος')).style?.fontSize, 28.0);
  });

  testWidgets('existing off-grid values display clamped and snapped', (
    tester,
  ) async {
    await settings.hebrewFontScale.set(1.1);
    await settings.greekFontScale.set(0.8);
    await settings.bibleFontScale.set(1.5);
    await settings.wordDetailsFontScale.set(1.3);
    await _pumpSection(tester);

    expect(find.text('1.1x'), findsOneWidget);
    expect(find.text('0.8x'), findsOneWidget);
    expect(find.text('1.5x'), findsOneWidget);
    expect(find.text('1.3x'), findsOneWidget);
  });

  testWidgets('cancel discards the previewed value', (tester) async {
    await _pumpSection(tester);
    await _openDialog(tester, 'Hebrew');

    await _setSlider(tester, 1.5);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(Slider), findsNothing);
    expect(settings.writesFor(_Target.hebrew), isEmpty);
    expect(settings.settingFor(_Target.hebrew).value, 1.0);
    expect(find.text('1.0x'), findsNWidgets(4));
  });

  testWidgets('dismissing the dialog persists nothing', (tester) async {
    await _pumpSection(tester);
    await _openDialog(tester, 'Greek');

    await _setSlider(tester, 1.5);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(find.byType(Slider), findsNothing);
    expect(settings.writesFor(_Target.greek), isEmpty);
    expect(settings.settingFor(_Target.greek).value, 1.0);
  });

  testWidgets('saving without changing the value is a no-op', (tester) async {
    await _pumpSection(tester);
    await _openDialog(tester, 'Lexicon');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(Slider), findsNothing);
    expect(settings.writesFor(_Target.lexicon), isEmpty);
  });

  testWidgets('saving an off-grid-equivalent value is a no-op', (tester) async {
    await settings.hebrewFontScale.set(1.4);
    settings.hebrewWrites.clear();
    await _pumpSection(tester);
    await _openDialog(tester, 'Hebrew');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(settings.writesFor(_Target.hebrew), isEmpty);
  });
}
