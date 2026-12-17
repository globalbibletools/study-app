import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/elements/DropdownInput.dart';
import 'package:gbt/design/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('renders an inset shadow and an optional leading icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: DropdownInput<String>(
                key: const Key('dropdown'),
                value: 'a',
                leadingIcon: const Icon(
                  Icons.language,
                  key: Key('leading-icon'),
                ),
                items: const [
                  DropdownMenuItem(value: 'a', child: Text('Alpha')),
                  DropdownMenuItem(value: 'b', child: Text('Beta')),
                ],
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Alpha'), findsOneWidget);
    expect(find.byKey(const Key('leading-icon')), findsOneWidget);
    expect(
      tester.getCenter(find.byKey(const Key('leading-icon'))).dx,
      lessThan(tester.getTopLeft(find.text('Alpha')).dx),
    );

    final shadow = find.descendant(
      of: find.byKey(const Key('dropdown')),
      matching: find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.foregroundPainter != null,
      ),
    );
    expect(shadow, findsOneWidget);
  });

  testWidgets(
    'shows the selection and calls onChanged when another is picked',
    (tester) async {
      var selected = 'a';
      final changes = <String?>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Center(
                child: SizedBox(
                  width: 300,
                  child: DropdownInput<String>(
                    value: selected,
                    items: const [
                      DropdownMenuItem(value: 'a', child: Text('Alpha')),
                      DropdownMenuItem(value: 'b', child: Text('Beta')),
                    ],
                    onChanged: (value) {
                      changes.add(value);
                      setState(() => selected = value!);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Alpha'), findsOneWidget);

      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Beta').last);
      await tester.pumpAndSettle();

      expect(changes, ['b']);
      expect(find.text('Beta'), findsOneWidget);
      expect(find.text('Alpha'), findsNothing);
    },
  );
}
