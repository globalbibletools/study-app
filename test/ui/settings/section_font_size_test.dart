import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/settings/section_font_size.dart';
import 'package:material_ui/material_ui.dart';

enum _Target { hebrew, greek, bible, lexicon }

class _RecordingUserSettings extends UserSettings {
  _RecordingUserSettings()
    : _scales = {for (final target in _Target.values) target: 1.0};

  final Map<_Target, double> _scales;
  final Map<_Target, int> _writes = {};

  double scaleFor(_Target target) => _scales[target]!;
  int writesFor(_Target target) => _writes[target] ?? 0;

  void _record(_Target target, double scale) {
    _writes[target] = writesFor(target) + 1;
    _scales[target] = scale;
  }

  @override
  double get hebrewFontScale => scaleFor(_Target.hebrew);
  @override
  Future<void> setHebrewFontScale(double scale) async =>
      _record(_Target.hebrew, scale);

  @override
  double get greekFontScale => scaleFor(_Target.greek);
  @override
  Future<void> setGreekFontScale(double scale) async =>
      _record(_Target.greek, scale);

  @override
  double get bibleFontScale => scaleFor(_Target.bible);
  @override
  Future<void> setBibleFontScale(double scale) async =>
      _record(_Target.bible, scale);

  @override
  double get wordDetailsFontScale => scaleFor(_Target.lexicon);
  @override
  Future<void> setWordDetailsFontScale(double scale) async =>
      _record(_Target.lexicon, scale);
}

const _cases = [
  (label: 'Hebrew', preview: 'א', target: _Target.hebrew),
  (label: 'Greek', preview: 'α', target: _Target.greek),
  (label: 'Second panel', preview: 'A a', target: _Target.bible),
  (label: 'Lexicon', preview: 'A a', target: _Target.lexicon),
];

Future<void> _pumpSection(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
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

  late _RecordingUserSettings settings;

  setUp(() async {
    await getIt.reset();
    settings = _RecordingUserSettings();
    getIt.registerSingleton<UserSettings>(settings);
  });

  tearDown(() async {
    await getIt.reset();
  });

  for (final entry in _cases) {
    testWidgets('${entry.label} commits once on save', (tester) async {
      await _pumpSection(tester);
      await _openDialog(tester, entry.label);

      await _setSlider(tester, 25);
      await _setSlider(tester, 35);
      await _setSlider(tester, 30);

      expect(tester.widget<Text>(find.text(entry.preview)).style?.fontSize, 30);
      expect(settings.writesFor(entry.target), 0);
      expect(settings.scaleFor(entry.target), 1.0);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.byType(Slider), findsNothing);
      expect(settings.writesFor(entry.target), 1);
      final expectedScale = entry.target == _Target.lexicon ? 30 / 14 : 1.5;
      expect(settings.scaleFor(entry.target), closeTo(expectedScale, 1e-9));
      expect(find.text('30'), findsOneWidget);
      for (final other in _Target.values.where((t) => t != entry.target)) {
        expect(settings.writesFor(other), 0);
      }
    });
  }

  testWidgets('cancel discards the previewed value', (tester) async {
    await _pumpSection(tester);
    await _openDialog(tester, 'Hebrew');

    await _setSlider(tester, 30);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(Slider), findsNothing);
    expect(settings.writesFor(_Target.hebrew), 0);
    expect(settings.scaleFor(_Target.hebrew), 1.0);
    expect(find.text('20'), findsNWidgets(3));
    expect(find.text('14'), findsOneWidget);
  });

  testWidgets('dismissing the dialog persists nothing', (tester) async {
    await _pumpSection(tester);
    await _openDialog(tester, 'Greek');

    await _setSlider(tester, 30);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(find.byType(Slider), findsNothing);
    expect(settings.writesFor(_Target.greek), 0);
    expect(settings.scaleFor(_Target.greek), 1.0);
  });

  testWidgets('saving without changing the value is a no-op', (tester) async {
    await _pumpSection(tester);
    await _openDialog(tester, 'Lexicon');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(Slider), findsNothing);
    expect(settings.writesFor(_Target.lexicon), 0);
  });
}
