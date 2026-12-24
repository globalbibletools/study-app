import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/components/zoom_wrapper.dart';
import 'package:gbt/design/typography.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({
  required double initialScale,
  required ValueChanged<double> onScaleChanged,
}) {
  return MaterialApp(
    home: Center(
      child: ZoomWrapper(
        initialScale: initialScale,
        minScale: UserSettings.minFontScale,
        maxScale: UserSettings.maxFontScale,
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

double _visualScale(WidgetTester tester) {
  final transform = tester.widget<Transform>(
    find
        .descendant(
          of: find.byType(ZoomWrapper),
          matching: find.byType(Transform),
        )
        .first,
  );
  return transform.transform.storage[0];
}

void main() {
  testWidgets('pinch stays continuous and commits on end', (tester) async {
    final changes = <double>[];
    await tester.pumpWidget(
      _wrap(initialScale: 1.0, onScaleChanged: changes.add),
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

    await first.moveBy(const Offset(-15, 0));
    await second.moveBy(const Offset(15, 0));
    await tester.pump();

    final visual = _visualScale(tester);
    expect(visual, greaterThan(1.25));
    expect(visual, lessThan(1.35));
    expect(changes, isEmpty);

    await first.up();
    await second.up();
    await tester.pump();

    expect(changes, hasLength(1));
    expect(changes.single, closeTo(1.3, 0.02));
    expect(_visualScale(tester), 1.0);
  });

  testWidgets('pinch clamps to the maximum scale bound', (tester) async {
    final changes = <double>[];
    await tester.pumpWidget(
      _wrap(initialScale: 1.4, onScaleChanged: changes.add),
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

    await first.moveBy(const Offset(-100, 0));
    await second.moveBy(const Offset(100, 0));
    await tester.pump();

    expect(_visualScale(tester), closeTo(1.5 / 1.4, 1e-6));

    await first.up();
    await second.up();
    await tester.pump();

    expect(changes.single, closeTo(1.5, 1e-9));
  });

  testWidgets('pinch clamps to the minimum scale bound', (tester) async {
    final changes = <double>[];
    await tester.pumpWidget(
      _wrap(initialScale: 0.9, onScaleChanged: changes.add),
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

    await first.moveBy(const Offset(-10, 0));
    await second.moveBy(const Offset(10, 0));
    await tester.pump();

    await first.moveBy(const Offset(50, 0));
    await second.moveBy(const Offset(-50, 0));
    await tester.pump();

    expect(_visualScale(tester), closeTo(0.8 / 0.9, 1e-6));

    await first.up();
    await second.up();
    await tester.pump();

    expect(changes.single, closeTo(0.8, 1e-9));
  });

  testWidgets('builder receives a scaled text theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(textTheme: TypeScale.textTheme),
        home: ZoomWrapper(
          initialScale: 1.5,
          minScale: UserSettings.minFontScale,
          maxScale: UserSettings.maxFontScale,
          onScaleChanged: (_) {},
          builder: (context, textTheme) =>
              Text('body', style: textTheme.bodyMedium),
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
