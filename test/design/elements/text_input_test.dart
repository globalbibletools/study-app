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

  testWidgets('does not derive read-only from the keyboard type', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(const TextInput(keyboardType: TextInputType.none)),
    );
    expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isFalse);
  });

  testWidgets('makes the field read-only when a keyboard builder is provided', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        TextInput(
          keyboardBuilder: (context, controller) =>
              const SizedBox(key: Key('keyboard')),
        ),
      ),
    );
    expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
    expect(find.byKey(const Key('keyboard')), findsNothing);
  });

  testWidgets('renders the keyboard below the field while focused', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        TextInput(
          keyboardBuilder: (context, controller) => const SizedBox(
            key: Key('keyboard'),
            height: 50,
            child: Text('keys'),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('keyboard')), findsNothing);

    await tester.tap(find.byType(TextField));
    await tester.pump();

    expect(find.byKey(const Key('keyboard')), findsOneWidget);
    final fieldRect = tester.getRect(find.byType(TextField));
    final keyboardRect = tester.getRect(find.byKey(const Key('keyboard')));
    expect(fieldRect.height, closeTo(36.0, 0.1));
    expect(keyboardRect.top, closeTo(fieldRect.bottom, 0.1));
  });

  testWidgets('uses an externally provided focus node', (tester) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      wrap(
        TextInput(
          focusNode: focusNode,
          keyboardBuilder: (context, controller) =>
              const SizedBox(key: Key('keyboard')),
        ),
      ),
    );

    focusNode.requestFocus();
    await tester.pump();
    expect(find.byKey(const Key('keyboard')), findsOneWidget);
  });

  testWidgets('hands the owned controller to the keyboard builder', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        TextInput(
          keyboardBuilder: (context, controller) => GestureDetector(
            key: const Key('keyboard'),
            behavior: HitTestBehavior.opaque,
            onTap: () => controller.value = const TextEditingValue(
              text: 'abc',
              selection: TextSelection.collapsed(offset: 3),
            ),
            child: const SizedBox(height: 50, child: Text('keys')),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.tap(find.byKey(const Key('keyboard')));
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'abc');
    expect(field.focusNode!.hasFocus, isTrue);
    expect(find.byKey(const Key('keyboard')), findsOneWidget);
  });

  testWidgets('hands an externally provided controller to the builder', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    TextEditingController? builtController;

    await tester.pumpWidget(
      wrap(
        TextInput(
          controller: controller,
          keyboardBuilder: (context, value) {
            builtController = value;
            return const SizedBox(key: Key('keyboard'), height: 50);
          },
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump();

    expect(builtController, same(controller));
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
