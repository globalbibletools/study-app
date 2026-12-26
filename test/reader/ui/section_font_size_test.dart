import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/ui/section_font_size.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:material_ui/material_ui.dart';

enum _Target { hebrew, greek, bible, lexicon }

class _FontSizeHost extends StatefulWidget {
  const _FontSizeHost();

  @override
  State<_FontSizeHost> createState() => _FontSizeHostState();
}

class _FontSizeHostState extends State<_FontSizeHost> {
  final Map<_Target, double> _scales = {
    for (final target in _Target.values) target: 1.0,
  };
  final Map<_Target, int> _writes = {};

  double scaleFor(_Target target) => _scales[target]!;
  int writesFor(_Target target) => _writes[target] ?? 0;

  void setRawScale(_Target target, double scale) {
    _scales[target] = scale;
  }

  Future<void> _record(_Target target, double scale) async {
    _writes[target] = writesFor(target) + 1;
    setState(() {
      _scales[target] = scale;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FontSizeSection(
      hebrewScale: scaleFor(_Target.hebrew),
      greekScale: scaleFor(_Target.greek),
      bibleScale: scaleFor(_Target.bible),
      lexiconScale: scaleFor(_Target.lexicon),
      onHebrewScaleChanged: (scale) => _record(_Target.hebrew, scale),
      onGreekScaleChanged: (scale) => _record(_Target.greek, scale),
      onBibleScaleChanged: (scale) => _record(_Target.bible, scale),
      onLexiconScaleChanged: (scale) => _record(_Target.lexicon, scale),
    );
  }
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

Future<_FontSizeHostState> _pumpSection(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: _FontSizeHost()),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Text size'));
  await tester.pumpAndSettle();
  return tester.state<_FontSizeHostState>(find.byType(_FontSizeHost));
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
      final host = await _pumpSection(tester);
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
      expect(host.writesFor(entry.target), 0);
      expect(host.scaleFor(entry.target), 1.0);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.byType(Slider), findsNothing);
      expect(host.writesFor(entry.target), 1);
      expect(host.scaleFor(entry.target), 1.4);
      expect(find.text('1.4x'), findsOneWidget);
      expect(find.text('1.0x'), findsNWidgets(3));
      for (final other in _Target.values.where((t) => t != entry.target)) {
        expect(host.writesFor(other), 0);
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
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: FontSizeSection(
            hebrewScale: 1.1,
            greekScale: 0.8,
            bibleScale: 1.5,
            lexiconScale: 1.3,
            onHebrewScaleChanged: _noop,
            onGreekScaleChanged: _noop,
            onBibleScaleChanged: _noop,
            onLexiconScaleChanged: _noop,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Text size'));
    await tester.pumpAndSettle();

    expect(find.text('1.1x'), findsOneWidget);
    expect(find.text('0.8x'), findsOneWidget);
    expect(find.text('1.5x'), findsOneWidget);
    expect(find.text('1.3x'), findsOneWidget);
  });

  testWidgets('cancel discards the previewed value', (tester) async {
    final host = await _pumpSection(tester);
    await _openDialog(tester, 'Hebrew');

    await _setSlider(tester, 1.5);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(Slider), findsNothing);
    expect(host.writesFor(_Target.hebrew), 0);
    expect(host.scaleFor(_Target.hebrew), 1.0);
    expect(find.text('1.0x'), findsNWidgets(4));
  });

  testWidgets('dismissing the dialog persists nothing', (tester) async {
    final host = await _pumpSection(tester);
    await _openDialog(tester, 'Greek');

    await _setSlider(tester, 1.5);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(find.byType(Slider), findsNothing);
    expect(host.writesFor(_Target.greek), 0);
    expect(host.scaleFor(_Target.greek), 1.0);
  });

  testWidgets('saving without changing the value is a no-op', (tester) async {
    final host = await _pumpSection(tester);
    await _openDialog(tester, 'Lexicon');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(Slider), findsNothing);
    expect(host.writesFor(_Target.lexicon), 0);
  });

  testWidgets('saving an off-grid-equivalent value is a no-op', (tester) async {
    final host = await _pumpSection(tester);
    host.setRawScale(_Target.hebrew, 1.4);
    await tester.pump();
    await _openDialog(tester, 'Hebrew');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(host.writesFor(_Target.hebrew), 0);
  });
}

Future<void> _noop(double _) async {}
