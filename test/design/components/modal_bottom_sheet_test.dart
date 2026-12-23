import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('renders handle and content at the height factor', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ModalBottomSheet(
            heightFactor: 0.5,
            child: Center(child: Text('sheet content')),
          ),
        ),
      ),
    );

    expect(find.text('sheet content'), findsOneWidget);
    expect(tester.getSize(find.byType(ModalBottomSheet)).height, 300);

    final handle = find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.constraints == BoxConstraints.tightFor(width: 40, height: 4),
    );
    expect(handle, findsOneWidget);
  });

  testWidgets('child inherits a transparent scaffold and flat app bar', (
    tester,
  ) async {
    late ThemeData childTheme;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          scaffoldBackgroundColor: const Color(0xFF123456),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFF654321),
            elevation: 4,
            scrolledUnderElevation: 8,
            surfaceTintColor: Color(0xFFABCDEF),
          ),
        ),
        home: Scaffold(
          body: ModalBottomSheet(
            heightFactor: 0.5,
            child: Builder(
              builder: (context) {
                childTheme = Theme.of(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );

    expect(childTheme.scaffoldBackgroundColor, Colors.transparent);
    expect(childTheme.appBarTheme.backgroundColor, Colors.transparent);
    expect(childTheme.appBarTheme.elevation, 0);
    expect(childTheme.appBarTheme.scrolledUnderElevation, 0);
    expect(childTheme.appBarTheme.surfaceTintColor, Colors.transparent);
  });

  testWidgets('show completes with the result when the sheet is popped', (
    tester,
  ) async {
    int? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await ModalBottomSheet.show<int>(
                  context,
                  heightFactor: 0.5,
                  builder: (sheetContext) => Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(sheetContext).pop(7),
                      child: const Text('close sheet'),
                    ),
                  ),
                );
              },
              child: const Text('open sheet'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();

    expect(find.text('close sheet'), findsOneWidget);
    expect(tester.getSize(find.byType(ModalBottomSheet)).height, 300);

    await tester.tap(find.text('close sheet'));
    await tester.pumpAndSettle();

    expect(find.text('close sheet'), findsNothing);
    expect(result, 7);
  });
}
