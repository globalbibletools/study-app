import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/elements/TextInput.dart';
import 'package:gbt/design/radius_scale.dart';
import 'package:gbt/design/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget wrap(Widget child, {double textScale = 1.0}) {
    return MaterialApp(
      theme: lightTheme,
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

  testWidgets('applies the shared field styling', (tester) async {
    await tester.pumpWidget(wrap(const TextInput()));

    expect(tester.getSize(find.byType(TextInput)).height, closeTo(36.0, 0.1));

    final field = tester.widget<TextField>(find.byType(TextField));
    final decoration = field.decoration!;
    expect(decoration.filled, isTrue);
    expect(decoration.fillColor, lightTheme.colorScheme.surfaceContainerLow);

    final border = decoration.border! as OutlineInputBorder;
    expect(border.borderRadius, BorderRadius.circular(RadiusScale.md));
    expect(border.borderSide, BorderSide.none);

    final focusedBorder = decoration.focusedBorder! as OutlineInputBorder;
    expect(focusedBorder.borderRadius, BorderRadius.circular(RadiusScale.md));
    expect(
      focusedBorder.borderSide,
      BorderSide(color: lightTheme.colorScheme.primary, width: 2),
    );

    expect(field.style?.fontSize, 14);
    expect(field.style?.fontWeight, FontWeight.w400);
  });

  testWidgets('tracks text scale with intrinsic height', (tester) async {
    for (final (scale, expectedHeight) in [(1.0, 36.0), (1.3, 42.0)]) {
      await tester.pumpWidget(wrap(const TextInput(), textScale: scale));

      expect(
        tester.getSize(find.byType(TextInput)).height,
        closeTo(expectedHeight, 0.1),
      );
    }
  });

  testWidgets('centers text vertically within the field', (tester) async {
    for (final scale in [1.0, 1.3]) {
      await tester.pumpWidget(wrap(const TextInput(), textScale: scale));

      final field = tester.getRect(find.byType(TextField));
      final editable = tester.getRect(find.byType(EditableText));
      expect(
        editable.top - field.top,
        closeTo(field.bottom - editable.bottom, 0.1),
      );
    }
  });

  testWidgets('renders an optional leading icon at the start', (tester) async {
    await tester.pumpWidget(wrap(const TextInput(leadingIcon: Icons.search)));

    final icon = find.byIcon(Icons.search);
    expect(icon, findsOneWidget);
    expect(tester.getSize(icon), const Size(18, 18));
    expect(
      tester.getCenter(icon).dx,
      lessThan(tester.getCenter(find.byType(TextField)).dx),
    );
    final iconTheme = IconTheme.of(tester.element(icon));
    expect(iconTheme.color, lightTheme.colorScheme.primary);
    expect(iconTheme.size, 18);
  });

  testWidgets('omits the leading icon when not provided', (tester) async {
    await tester.pumpWidget(wrap(const TextInput()));

    expect(find.byType(Icon), findsNothing);
  });

  testWidgets('maps TextInputType.none to a read-only field', (tester) async {
    await tester.pumpWidget(
      wrap(const TextInput(keyboardType: TextInputType.none)),
    );
    expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
  });

  testWidgets('reports changed and submitted text', (tester) async {
    String? changed;
    String? submitted;

    await tester.pumpWidget(
      wrap(
        TextInput(
          initialValue: 'Start',
          textInputAction: TextInputAction.done,
          onChanged: (value) => changed = value,
          onSubmitted: (value) => submitted = value,
        ),
      ),
    );

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'Start');

    await tester.enterText(find.byType(TextField), 'Morning Reading');
    await tester.pump();
    expect(changed, 'Morning Reading');

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(submitted, 'Morning Reading');
  });
}
