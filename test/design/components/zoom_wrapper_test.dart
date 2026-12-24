import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/components/zoom_wrapper.dart';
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
        builder: (context, scale) =>
            SizedBox(width: 200, height: 200, child: Text('scale $scale')),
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
  testWidgets('pinch stays continuous and commits the snapped scale', (
    tester,
  ) async {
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

    expect(changes, [1.25]);
    expect(_visualScale(tester), 1.0);
  });

  testWidgets('pinch clamps to the maximum scale bound', (tester) async {
    final changes = <double>[];
    await tester.pumpWidget(
      _wrap(initialScale: 1.75, onScaleChanged: changes.add),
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

    expect(_visualScale(tester), closeTo(2.0 / 1.75, 1e-6));

    await first.up();
    await second.up();
    await tester.pump();

    expect(changes, [2.0]);
  });

  testWidgets('pinch clamps to the minimum scale bound', (tester) async {
    final changes = <double>[];
    await tester.pumpWidget(
      _wrap(initialScale: 0.75, onScaleChanged: changes.add),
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

    expect(_visualScale(tester), closeTo(0.5 / 0.75, 1e-6));

    await first.up();
    await second.up();
    await tester.pump();

    expect(changes, [0.5]);
  });
}
