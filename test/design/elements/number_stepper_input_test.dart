import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/elements/number_stepper_input.dart';
import 'package:gbt/design/spacing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget buildStepper({
    num initialValue = 5,
    num minValue = 1,
    num? maxValue,
    num step = 1,
    bool allowDecimal = false,
    IconData? leadingIcon,
    TextScaler textScaler = TextScaler.noScaling,
    ValueChanged<num>? onChanged,
  }) {
    return MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child!,
      ),
      home: Material(
        child: Center(
          child: NumberStepperInput(
            initialValue: initialValue,
            minValue: minValue,
            maxValue: maxValue,
            step: step,
            allowDecimal: allowDecimal,
            leadingIcon: leadingIcon,
            keyPrefix: 'test',
            onChanged: onChanged ?? (_) {},
          ),
        ),
      ),
    );
  }

  testWidgets('increments and decrements within bounds', (tester) async {
    final changes = <num>[];
    await tester.pumpWidget(
      buildStepper(initialValue: 5, onChanged: changes.add),
    );

    await tester.tap(find.byKey(const Key('test-increase')));
    await tester.pump();
    expect(changes, [6]);
    expect(find.text('6'), findsOneWidget);

    await tester.tap(find.byKey(const Key('test-decrease')));
    await tester.pump();
    expect(changes, [6, 5]);
  });

  testWidgets('clamps to min and max bounds and respects step', (tester) async {
    final changes = <num>[];
    await tester.pumpWidget(
      buildStepper(
        initialValue: 2,
        minValue: 1,
        maxValue: 3,
        step: 2,
        onChanged: changes.add,
      ),
    );

    await tester.tap(find.byKey(const Key('test-decrease')));
    await tester.pump();
    expect(changes, isEmpty);

    await tester.tap(find.byKey(const Key('test-increase')));
    await tester.pump();
    expect(changes, [3]);

    await tester.tap(find.byKey(const Key('test-increase')));
    await tester.pump();
    expect(changes, [3]);
  });

  testWidgets('accepts decimal input when enabled', (tester) async {
    final changes = <num>[];
    await tester.pumpWidget(
      buildStepper(
        initialValue: 0,
        minValue: 0,
        allowDecimal: true,
        onChanged: changes.add,
      ),
    );

    await tester.enterText(find.byType(TextField), '5.5');
    await tester.pump();

    expect(changes.last, 5.5);
    expect(find.text('5.5'), findsOneWidget);
  });

  testWidgets('accepts typed integer values', (tester) async {
    final changes = <num>[];
    await tester.pumpWidget(
      buildStepper(initialValue: 5, maxValue: 100, onChanged: changes.add),
    );

    await tester.enterText(find.byType(TextField), '42');
    await tester.pump();

    expect(changes.last, 42);
    expect(find.text('42'), findsOneWidget);
  });

  testWidgets('renders the field shadow, fill, and rounded corners', (
    tester,
  ) async {
    await tester.pumpWidget(buildStepper());

    final shadow = find.byKey(const Key('test-field-shadow'));
    expect(shadow, findsOneWidget);
    expect(tester.widget<CustomPaint>(shadow).painter, isNotNull);

    final field = find.descendant(
      of: find.byType(NumberStepperInput),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).borderRadius ==
                BorderRadius.circular(14),
      ),
    );
    expect(field, findsOneWidget);
    final decoration =
        tester.widget<Container>(field).decoration! as BoxDecoration;
    final context = tester.element(find.byType(NumberStepperInput));
    expect(decoration.color, Theme.of(context).colorScheme.surfaceContainerLow);
  });

  testWidgets('renders an optional leading icon inside the input', (
    tester,
  ) async {
    await tester.pumpWidget(buildStepper(leadingIcon: Icons.timer_outlined));

    final icon = find.byIcon(Icons.timer_outlined);
    expect(icon, findsOneWidget);

    final iconCenter = tester.getCenter(icon);
    final fieldCenter = tester.getCenter(
      find.byKey(const Key('test-field-shadow')),
    );
    expect(iconCenter.dx, lessThan(fieldCenter.dx));
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('uses spacing tokens for padding and gaps', (tester) async {
    await tester.pumpWidget(buildStepper(leadingIcon: Icons.timer_outlined));

    final row = tester.widget<Row>(
      find.descendant(
        of: find.byType(NumberStepperInput),
        matching: find.byWidgetPredicate(
          (widget) => widget is Row && widget.spacing == Spacing.xs,
        ),
      ),
    );
    expect(row.spacing, Spacing.xs);
  });

  for (final (scale, expectedHeight) in [(1.0, 48.0), (1.3, 55.2)]) {
    testWidgets('field and buttons match the standard height at scale $scale', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildStepper(textScaler: TextScaler.linear(scale)),
      );

      final fieldHeight = tester
          .getSize(find.byKey(const Key('test-field-shadow')))
          .height;
      final decreaseSize = tester.getSize(
        find.byKey(const Key('test-decrease')),
      );
      final increaseSize = tester.getSize(
        find.byKey(const Key('test-increase')),
      );

      expect(fieldHeight, closeTo(expectedHeight, 0.01));
      expect(decreaseSize.height, closeTo(expectedHeight, 0.01));
      expect(increaseSize.height, closeTo(expectedHeight, 0.01));
      expect(decreaseSize.width, closeTo(decreaseSize.height, 0.01));
      expect(increaseSize.width, closeTo(increaseSize.height, 0.01));
      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in [1.0, 1.3]) {
    testWidgets('renders 12345 without overflow at text scale $scale', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildStepper(initialValue: 12345, textScaler: TextScaler.linear(scale)),
      );

      expect(find.text('12345'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final fieldRect = tester.getRect(
        find.byKey(const Key('test-field-shadow')),
      );
      final textRect = tester.getRect(find.text('12345'));
      expect(fieldRect.left, lessThanOrEqualTo(textRect.left));
      expect(fieldRect.right, greaterThanOrEqualTo(textRect.right));
      expect(tester.takeException(), isNull);
    });
  }
}
