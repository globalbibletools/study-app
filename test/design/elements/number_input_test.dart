import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/elements/NumberInput.dart';
import 'package:gbt/design/elements/TextInput.dart';
import 'package:gbt/design/input_style.dart';
import 'package:gbt/design/spacing.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget wrap(
    Widget child, {
    double textScale = 1.0,
    Locale locale = const Locale('en'),
  }) {
    return MaterialApp(
      theme: lightTheme,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(body: Center(child: child)),
        ),
      ),
    );
  }

  Widget controlled({
    num initialValue = 5,
    ValueChanged<num>? onChanged,
    bool enableStepper = false,
    bool isExpanded = false,
    num? minValue,
    num? maxValue,
    num step = 1,
    int precision = 0,
    IconData? leadingIcon,
  }) {
    return StatefulBuilder(
      builder: (context, setState) => NumberInput(
        value: initialValue,
        onChanged: (value) {
          onChanged?.call(value);
        },
        enableStepper: enableStepper,
        isExpanded: isExpanded,
        minValue: minValue,
        maxValue: maxValue,
        step: step,
        precision: precision,
        leadingIcon: leadingIcon,
      ),
    );
  }

  TextField fieldOf(WidgetTester tester) {
    return tester.widget<TextField>(
      find.descendant(
        of: find.byType(NumberInput),
        matching: find.byType(TextField),
      ),
    );
  }

  BoxDecoration decorationOf(WidgetTester tester) {
    final box = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(NumberInput),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    return box.decoration as BoxDecoration;
  }

  Rect buttonRect(WidgetTester tester, IconData icon) {
    return tester.getRect(
      find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton)),
    );
  }

  Future<void> blur(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
  }

  testWidgets('matches shared input height at every text scale', (
    tester,
  ) async {
    for (final scale in [0.5, 1.0, 1.3, 2.0]) {
      await tester.pumpWidget(
        wrap(controlled(enableStepper: true), textScale: scale),
      );
      final context = tester.element(find.byType(NumberInput));
      expect(
        tester.getSize(find.byType(NumberInput)).height,
        closeTo(InputStyle.heightOf(context), 0.1),
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(wrap(controlled(), textScale: scale));
      expect(
        tester.getSize(find.byType(NumberInput)).height,
        closeTo(InputStyle.heightOf(context), 0.1),
      );
    }
  });

  testWidgets('matches TextInput height', (tester) async {
    await tester.pumpWidget(
      wrap(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 100, child: TextInput()),
            controlled(enableStepper: true),
          ],
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(NumberInput)).height,
      closeTo(tester.getSize(find.byType(TextInput)).height, 0.1),
    );
  });

  testWidgets('uses shared fill, radius, and whole-container focus border', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(controlled(enableStepper: true)));

    var decoration = decorationOf(tester);
    expect(
      decoration.color,
      InputStyle.fillColor(tester.element(find.byType(NumberInput))),
    );
    expect(decoration.borderRadius, InputStyle.borderRadius());
    expect(decoration.border, isNull);

    await tester.tap(find.byType(TextField));
    await tester.pump();

    decoration = decorationOf(tester);
    final border = decoration.border! as Border;
    expect(border.top.color, lightTheme.colorScheme.primary);
    expect(border.top.width, 2);
    expect(border.bottom.width, 2);
    expect(border.left.width, 2);
    expect(border.right.width, 2);
  });

  testWidgets('renders optional leading icon', (tester) async {
    await tester.pumpWidget(wrap(controlled(leadingIcon: Icons.schedule)));

    final icon = find.byIcon(Icons.schedule);
    expect(icon, findsOneWidget);
    expect(tester.getSize(icon), const Size(18, 18));
    final theme = IconTheme.of(tester.element(icon));
    expect(theme.color, lightTheme.colorScheme.primary);
    expect(theme.size, 18);
    expect(
      tester.getCenter(icon).dx,
      lessThan(tester.getCenter(find.byType(TextField)).dx),
    );
  });

  testWidgets('omits buttons when stepper is disabled', (tester) async {
    await tester.pumpWidget(wrap(controlled()));

    expect(find.byIcon(Icons.remove), findsNothing);
    expect(find.byIcon(Icons.add), findsNothing);
  });

  testWidgets('renders compact stepper buttons in order with labels', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(controlled(enableStepper: true)));

    final minus = find.byIcon(Icons.remove);
    final plus = find.byIcon(Icons.add);
    expect(minus, findsOneWidget);
    expect(plus, findsOneWidget);
    expect(tester.getCenter(minus).dx, lessThan(tester.getCenter(plus).dx));
    expect(find.byTooltip('Decrease'), findsOneWidget);
    expect(find.byTooltip('Increase'), findsOneWidget);
    expect(
      tester.getCenter(minus).dy,
      closeTo(tester.getCenter(find.byType(NumberInput)).dy, 0.1),
    );
  });

  testWidgets('uses localized stepper labels', (tester) async {
    await tester.pumpWidget(
      wrap(controlled(enableStepper: true), locale: const Locale('fr')),
    );

    expect(find.byTooltip('Diminuer'), findsOneWidget);
    expect(find.byTooltip('Augmenter'), findsOneWidget);
  });

  testWidgets('aligns text to the start', (tester) async {
    await tester.pumpWidget(wrap(controlled()));

    expect(fieldOf(tester).textAlign, TextAlign.start);
  });

  testWidgets('uses compact stepper spacing and edge padding', (tester) async {
    await tester.pumpWidget(
      wrap(controlled(initialValue: 10, enableStepper: true)),
    );
    final context = tester.element(find.byType(NumberInput));
    final inputRect = tester.getRect(find.byType(NumberInput));
    final fieldRect = tester.getRect(find.byType(TextField));
    final minusRect = buttonRect(tester, Icons.remove);
    final plusRect = buttonRect(tester, Icons.add);

    expect(minusRect.left - fieldRect.right, closeTo(Spacing.sm, 0.1));
    expect(plusRect.left - minusRect.right, closeTo(0, 0.1));
    expect(inputRect.right - plusRect.right, closeTo(Spacing.xs, 0.1));
    expect(
      plusRect.top - inputRect.top,
      closeTo((InputStyle.heightOf(context) - plusRect.height) / 2, 0.1),
    );
  });

  testWidgets('does not shift content when focused', (tester) async {
    await tester.pumpWidget(
      wrap(controlled(enableStepper: true, leadingIcon: Icons.schedule)),
    );
    final iconBefore = tester.getRect(find.byIcon(Icons.schedule));
    final minusBefore = buttonRect(tester, Icons.remove);
    final plusBefore = buttonRect(tester, Icons.add);
    final fieldBefore = tester.getRect(find.byType(TextField));

    await tester.tap(find.byType(TextField));
    await tester.pump();

    expect(decorationOf(tester).border, isNotNull);
    expect(tester.getRect(find.byIcon(Icons.schedule)), iconBefore);
    expect(buttonRect(tester, Icons.remove), minusBefore);
    expect(buttonRect(tester, Icons.add), plusBefore);
    expect(tester.getRect(find.byType(TextField)), fieldBefore);
  });

  testWidgets('formats values with precision and strips trailing zeros', (
    tester,
  ) async {
    for (final (value, expected) in [
      (5, '5'),
      (5.0, '5'),
      (5.5, '5.5'),
      (5.50, '5.5'),
      (0.05, '0.05'),
      (1.239, '1.23'),
    ]) {
      await tester.pumpWidget(
        wrap(controlled(initialValue: value, precision: 2)),
      );
      expect(fieldOf(tester).controller!.text, expected, reason: '$value');
    }
  });

  testWidgets('uses the locale decimal separator and accepts both separators', (
    tester,
  ) async {
    final changes = <num>[];
    await tester.pumpWidget(
      wrap(
        controlled(
          initialValue: 5.5,
          precision: 1,
          maxValue: 20,
          onChanged: changes.add,
        ),
        locale: const Locale('fr'),
      ),
    );
    expect(fieldOf(tester).controller!.text, '5,5');

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '6,5');
    await blur(tester);
    expect(changes, [6.5]);
    expect(fieldOf(tester).controller!.text, '6,5');

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '7.5');
    await blur(tester);
    expect(changes, [6.5, 7.5]);
    expect(fieldOf(tester).controller!.text, '7,5');
  });

  testWidgets('keeps Latin digits', (tester) async {
    await tester.pumpWidget(wrap(controlled(initialValue: 5)));
    await tester.tap(find.byType(TextField));
    await tester.pump();

    await tester.enterText(find.byType(TextField), '٥');
    await tester.pump();
    expect(fieldOf(tester).controller!.text, '5');
  });

  testWidgets('validates precision, step, and bounds', (tester) async {
    expect(
      () => NumberInput(value: 0, onChanged: (_) {}, step: 0.5, precision: 0),
      throwsAssertionError,
    );
    expect(
      () => NumberInput(value: 0, onChanged: (_) {}, step: 0.001, precision: 2),
      throwsAssertionError,
    );
    expect(
      () => NumberInput(value: 0, onChanged: (_) {}, step: 0, precision: 0),
      throwsAssertionError,
    );
    expect(
      () => NumberInput(value: 0, onChanged: (_) {}, minValue: 5, maxValue: 1),
      throwsAssertionError,
    );
    expect(
      () => NumberInput(value: 0, onChanged: (_) {}, precision: -1),
      throwsAssertionError,
    );
    expect(
      () => NumberInput(value: 0, onChanged: (_) {}, minValue: 0.5),
      throwsAssertionError,
    );
  });

  testWidgets('steps exactly in integer units at the configured precision', (
    tester,
  ) async {
    final changes = <num>[];
    await tester.pumpWidget(
      wrap(
        controlled(
          initialValue: 0.1,
          precision: 2,
          step: 0.2,
          enableStepper: true,
          onChanged: changes.add,
        ),
      ),
    );
    expect(fieldOf(tester).controller!.text, '0.1');

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();

    expect(changes, [0.3]);
    expect(fieldOf(tester).controller!.text, '0.3');
  });

  testWidgets('controlled value updates display while unfocused', (
    tester,
  ) async {
    num value = 5;
    late StateSetter setState;
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setter) {
            setState = setter;
            return NumberInput(value: value, onChanged: (_) {});
          },
        ),
      ),
    );
    expect(fieldOf(tester).controller!.text, '5');

    setState(() => value = 12);
    await tester.pump();
    expect(fieldOf(tester).controller!.text, '12');
  });

  testWidgets('does not overwrite focused edits but syncs external change', (
    tester,
  ) async {
    num value = 5;
    late StateSetter setState;
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setter) {
            setState = setter;
            return NumberInput(value: value, onChanged: (_) {});
          },
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    setState(() => value = 7);
    await tester.pump();
    expect(fieldOf(tester).controller!.text, '5');

    await blur(tester);
    expect(fieldOf(tester).controller!.text, '7');

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '9');
    setState(() => value = 8);
    await tester.pump();
    expect(fieldOf(tester).controller!.text, '9');

    await blur(tester);
    expect(fieldOf(tester).controller!.text, '9');
  });

  testWidgets('commits edits on blur only when valid and changed', (
    tester,
  ) async {
    final changes = <num>[];
    await tester.pumpWidget(wrap(controlled(onChanged: changes.add)));

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '15');
    await tester.pump();
    expect(changes, isEmpty);
    expect(fieldOf(tester).controller!.text, '15');

    await blur(tester);
    expect(changes, [15]);

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '15');
    await blur(tester);
    expect(changes, [15]);
  });

  testWidgets('clamps on blur and never while typing', (tester) async {
    final changes = <num>[];
    await tester.pumpWidget(
      wrap(
        controlled(
          initialValue: 5,
          minValue: 1,
          maxValue: 10,
          onChanged: changes.add,
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '99');
    await tester.pump();
    expect(fieldOf(tester).controller!.text, '99');
    expect(changes, isEmpty);

    await blur(tester);
    expect(changes, [10]);
    expect(fieldOf(tester).controller!.text, '10');

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '0');
    await blur(tester);
    expect(changes, [10, 1]);
    expect(fieldOf(tester).controller!.text, '1');
  });

  testWidgets('drops a trailing decimal point and truncates decimals on blur', (
    tester,
  ) async {
    final changes = <num>[];
    await tester.pumpWidget(
      wrap(controlled(initialValue: 5, precision: 2, onChanged: changes.add)),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '6.');
    await tester.pump();
    expect(fieldOf(tester).controller!.text, '6.');
    await blur(tester);
    expect(changes, [6]);
    expect(fieldOf(tester).controller!.text, '6');

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '7.239');
    await blur(tester);
    expect(changes, [6, 7.23]);
    expect(fieldOf(tester).controller!.text, '7.23');
  });

  testWidgets('reverts invalid, partial, and empty input on blur', (
    tester,
  ) async {
    final changes = <num>[];
    await tester.pumpWidget(
      wrap(controlled(initialValue: 5, onChanged: changes.add)),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(fieldOf(tester).controller!.text, '');
    await blur(tester);
    expect(fieldOf(tester).controller!.text, '5');
    expect(changes, isEmpty);

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '-');
    await tester.pump();
    expect(fieldOf(tester).controller!.text, '-');
    await blur(tester);
    expect(fieldOf(tester).controller!.text, '5');
    expect(changes, isEmpty);
  });

  testWidgets(
    'stepper emits immediately, commits text first, and keeps focus',
    (tester) async {
      final changes = <num>[];
      await tester.pumpWidget(
        wrap(
          controlled(
            initialValue: 5,
            minValue: 1,
            maxValue: 9,
            enableStepper: true,
            onChanged: changes.add,
          ),
        ),
      );

      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), '7');
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();

      expect(changes, [8]);
      expect(fieldOf(tester).controller!.text, '8');
      expect(fieldOf(tester).focusNode!.hasFocus, isTrue);

      await tester.enterText(find.byType(TextField), '');
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      expect(changes, [8, 9]);
      expect(fieldOf(tester).controller!.text, '9');

      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      expect(changes, [8, 9]);
      expect(fieldOf(tester).controller!.text, '9');
      expect(
        tester
            .widget<IconButton>(
              find.ancestor(
                of: find.byIcon(Icons.add),
                matching: find.byType(IconButton),
              ),
            )
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('stepper clamps current text before stepping', (tester) async {
    final changes = <num>[];
    await tester.pumpWidget(
      wrap(
        controlled(
          initialValue: 5,
          minValue: 1,
          enableStepper: true,
          onChanged: changes.add,
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '0');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();

    expect(changes, [2]);
    expect(fieldOf(tester).controller!.text, '2');
  });

  testWidgets('hugs content with a three-digit minimum and grows with text', (
    tester,
  ) async {
    Future<double> widthFor(num value, {bool enableStepper = false}) async {
      await tester.pumpWidget(
        wrap(controlled(initialValue: value, enableStepper: enableStepper)),
      );
      return tester.getSize(find.byType(NumberInput)).width;
    }

    final oneDigit = await widthFor(1);
    final threeDigits = await widthFor(123);
    final fiveDigits = await widthFor(12345);

    expect(threeDigits, closeTo(oneDigit, 0.1));
    expect(fiveDigits, greaterThan(threeDigits));
    expect(await widthFor(123, enableStepper: true), greaterThan(threeDigits));
  });

  testWidgets('fills available width when expanded with buttons at end', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        SizedBox(
          width: 300,
          child: controlled(
            initialValue: 12,
            enableStepper: true,
            isExpanded: true,
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(NumberInput)).width, closeTo(300, 0.1));
    final plus = find.byIcon(Icons.add);
    expect(tester.getCenter(plus).dx, greaterThan(250));
    expect(
      tester.getCenter(plus).dx,
      greaterThan(tester.getCenter(find.byType(TextField)).dx),
    );
  });
}
