import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/components/zoom_wrapper.dart';
import 'package:gbt/design/typography.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({
  required double initialScale,
  required ValueChanged<double> onScaleChanged,
}) {
  return MaterialApp(
    home: Center(
      child: ZoomWrapper(
        initialScale: initialScale,
        minScale: SettingsRepository.minFontScale,
        maxScale: SettingsRepository.maxFontScale,
        onScaleChanged: onScaleChanged,
        builder: (context, textTheme) => SizedBox(
          width: 200,
          height: 200,
          child: Text('body', style: textTheme.bodyMedium),
        ),
      ),
    ),
  );
}

Widget _wrapScrollable({
  required ScrollController controller,
  required ValueChanged<double> onScaleChanged,
}) {
  return MaterialApp(
    home: Center(
      child: ZoomWrapper(
        initialScale: 1.0,
        minScale: SettingsRepository.minFontScale,
        maxScale: SettingsRepository.maxFontScale,
        onScaleChanged: onScaleChanged,
        builder: (context, textTheme) => SizedBox(
          width: 200,
          height: 200,
          child: ListView.builder(
            controller: controller,
            itemCount: 40,
            itemBuilder: (context, index) => SizedBox(
              height: 40,
              child: Text('item $index', style: textTheme.bodyMedium),
            ),
          ),
        ),
      ),
    ),
  );
}

class _LiveZoomHarness extends StatefulWidget {
  const _LiveZoomHarness({required this.initialScale});

  final double initialScale;

  @override
  State<_LiveZoomHarness> createState() => _LiveZoomHarnessState();
}

class _LiveZoomHarnessState extends State<_LiveZoomHarness> {
  late double _scale = widget.initialScale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(textTheme: TypeScale.textTheme),
      home: Center(
        child: ZoomWrapper(
          initialScale: _scale,
          minScale: SettingsRepository.minFontScale,
          maxScale: SettingsRepository.maxFontScale,
          onScaleChanged: (scale) => setState(() => _scale = scale),
          builder: (context, textTheme) => SizedBox(
            width: 200,
            height: 200,
            child: Text('body', style: textTheme.bodyMedium),
          ),
        ),
      ),
    );
  }
}

Future<(TestGesture, TestGesture)> _startPinch(
  WidgetTester tester, {
  double halfSpan = 50,
}) async {
  final center = tester.getCenter(find.byType(ZoomWrapper));
  final first = await tester.startGesture(
    center - Offset(halfSpan, 0),
    pointer: 1,
  );
  final second = await tester.startGesture(
    center + Offset(halfSpan, 0),
    pointer: 2,
  );
  await tester.pump();
  return (first, second);
}

void main() {
  testWidgets('pinch emits each crossed 0.1 step during the gesture', (
    tester,
  ) async {
    final changes = <double>[];
    await tester.pumpWidget(
      _wrap(initialScale: 1.0, onScaleChanged: changes.add),
    );

    final (first, second) = await _startPinch(tester);

    for (var step = 0; step < 5; step++) {
      await first.moveBy(const Offset(-5, 0));
      await second.moveBy(const Offset(5, 0));
      await tester.pump();
    }

    expect(changes, [1.1, 1.2, 1.3, 1.4, 1.5]);
    expect(
      changes,
      everyElement(
        predicate<double>(
          (scale) => scale == SettingsRepository.normalizeFontScale(scale),
        ),
      ),
    );

    await first.up();
    await second.up();
    await tester.pump();

    expect(changes, [1.1, 1.2, 1.3, 1.4, 1.5]);
  });

  testWidgets('pinch updates the rendered text at each step', (tester) async {
    await tester.pumpWidget(const _LiveZoomHarness(initialScale: 1.0));
    final baseFontSize = TypeScale.textTheme.bodyMedium!.fontSize!;

    final (first, second) = await _startPinch(tester);

    await first.moveBy(const Offset(-15, 0));
    await second.moveBy(const Offset(15, 0));
    await tester.pump();

    final style = tester.widget<Text>(find.text('body')).style!;
    expect(style.fontSize, closeTo(baseFontSize * 1.3, 1e-6));

    await first.moveBy(const Offset(-10, 0));
    await second.moveBy(const Offset(10, 0));
    await tester.pump();

    expect(
      tester.widget<Text>(find.text('body')).style!.fontSize,
      closeTo(baseFontSize * 1.5, 1e-6),
    );

    await first.up();
    await second.up();
    await tester.pump();
  });

  testWidgets('pinch within one step does not emit', (tester) async {
    final changes = <double>[];
    await tester.pumpWidget(
      _wrap(initialScale: 1.0, onScaleChanged: changes.add),
    );

    final (first, second) = await _startPinch(tester);

    await first.moveBy(const Offset(-2, 0));
    await second.moveBy(const Offset(2, 0));
    await tester.pump();

    await first.up();
    await second.up();
    await tester.pump();

    expect(changes, isEmpty);
  });

  testWidgets('pinch clamps to the maximum scale bound', (tester) async {
    final changes = <double>[];
    await tester.pumpWidget(
      _wrap(initialScale: 1.4, onScaleChanged: changes.add),
    );

    final (first, second) = await _startPinch(tester);

    await first.moveBy(const Offset(-100, 0));
    await second.moveBy(const Offset(100, 0));
    await tester.pump();

    expect(changes, [1.5]);

    await first.up();
    await second.up();
    await tester.pump();

    expect(changes, [1.5]);
  });

  testWidgets('pinch clamps to the minimum scale bound', (tester) async {
    final changes = <double>[];
    await tester.pumpWidget(
      _wrap(initialScale: 0.9, onScaleChanged: changes.add),
    );

    final (first, second) = await _startPinch(tester);

    await first.moveBy(const Offset(50, 0));
    await second.moveBy(const Offset(-40, 0));
    await tester.pump();

    expect(changes, [0.8]);

    await first.up();
    await second.up();
    await tester.pump();

    expect(changes, [0.8]);
  });

  testWidgets('one-finger drag scrolls without zooming', (tester) async {
    final changes = <double>[];
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _wrapScrollable(controller: controller, onScaleChanged: changes.add),
    );

    final center = tester.getCenter(find.byType(ZoomWrapper));
    final gesture = await tester.startGesture(center);
    await gesture.moveBy(const Offset(0, -20));
    await tester.pump();
    await gesture.moveBy(const Offset(0, -60));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(controller.offset, greaterThan(0));
    expect(changes, isEmpty);
  });

  testWidgets('pinch does not scroll the child view', (tester) async {
    final changes = <double>[];
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _wrapScrollable(controller: controller, onScaleChanged: changes.add),
    );

    final center = tester.getCenter(find.byType(ZoomWrapper));
    final first = await tester.startGesture(
      center - const Offset(50, 0),
      pointer: 1,
    );
    final second = await tester.startGesture(
      center + const Offset(50, 0),
      pointer: 2,
    );
    await tester.pump();

    await second.moveBy(const Offset(0, -30));
    await tester.pump();
    await second.moveBy(const Offset(0, -30));
    await tester.pump();
    await first.moveBy(const Offset(0, 60));
    await tester.pump();

    await first.up();
    await second.up();
    await tester.pumpAndSettle();

    expect(changes, isNotEmpty);
    expect(controller.offset, 0);
  });

  testWidgets('builder receives a scaled text theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(textTheme: TypeScale.textTheme),
        home: ZoomWrapper(
          initialScale: 1.5,
          minScale: SettingsRepository.minFontScale,
          maxScale: SettingsRepository.maxFontScale,
          onScaleChanged: (_) {},
          builder: (context, textTheme) => SizedBox(
            width: 200,
            height: 200,
            child: Text('body', style: textTheme.bodyMedium),
          ),
        ),
      ),
    );

    final style = tester.widget<Text>(find.text('body')).style!;
    final base = TypeScale.textTheme.bodyMedium!;
    expect(style.fontSize, base.fontSize! * 1.5);
    expect(style.height, base.height);
    expect(style.fontWeight, base.fontWeight);
  });
}
