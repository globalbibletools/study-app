import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/elements/DropdownInput.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/design/typography.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('renders an optional leading icon in the primary color', (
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
    expect(
      DefaultTextStyle.of(tester.element(find.text('Alpha'))).style.fontFamily,
      TypeScale.fontFamily,
    );
    expect(find.byKey(const Key('leading-icon')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('leading-icon'))),
      const Size(24, 24),
    );
    expect(
      tester.getCenter(find.byKey(const Key('leading-icon'))).dx,
      lessThan(tester.getTopLeft(find.text('Alpha')).dx),
    );
    final iconTheme = IconTheme.of(
      tester.element(find.byKey(const Key('leading-icon'))),
    );
    expect(iconTheme.color, lightTheme.colorScheme.primary);
    expect(iconTheme.size, 24);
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
      expect(
        DefaultTextStyle.of(
          tester.element(find.text('Beta').last),
        ).style.fontFamily,
        TypeScale.fontFamily,
      );
      await tester.tap(find.text('Beta').last);
      await tester.pumpAndSettle();

      expect(changes, ['b']);
      expect(find.text('Beta'), findsOneWidget);
      expect(find.text('Alpha'), findsNothing);
    },
  );

  for (final (scale, expectedHeight) in [(1.0, 36.0), (1.3, 42.0)]) {
    testWidgets('sizes to $expectedHeight at text scale $scale', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: DropdownInput<String>(
                  key: const Key('dropdown'),
                  value: 'a',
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

      expect(
        tester.getSize(find.byKey(const Key('dropdown'))).height,
        closeTo(expectedHeight, 0.1),
      );
    });
  }
}
