import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/components/bottom_sheet_header.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpHeader(
    WidgetTester tester, {
    required List<Widget> actions,
    double width = 400,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: BottomSheetHeader(
                title: const Text('Title'),
                actions: actions,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('centers the title with no trailing actions', (tester) async {
    await pumpHeader(tester, actions: const []);

    expect(tester.getCenter(find.text('Title')).dx, closeTo(200, 0.5));
  });

  testWidgets('centers the title with one trailing action', (tester) async {
    await pumpHeader(
      tester,
      actions: [IconButton(onPressed: () {}, icon: const Icon(Icons.copy))],
    );

    expect(tester.getCenter(find.text('Title')).dx, closeTo(200, 0.5));
  });

  testWidgets('left aligns the title with two trailing actions', (
    tester,
  ) async {
    await pumpHeader(
      tester,
      actions: [
        IconButton(onPressed: () {}, icon: const Icon(Icons.copy)),
        IconButton(onPressed: () {}, icon: const Icon(Icons.list)),
      ],
    );

    final titleLeft = tester.getTopLeft(find.text('Title')).dx;
    expect(titleLeft, closeTo(16, 0.5));
    expect(tester.getCenter(find.byIcon(Icons.copy)).dx, lessThan(400));
    expect(
      tester.getCenter(find.byIcon(Icons.copy)).dx,
      lessThan(tester.getCenter(find.byIcon(Icons.list)).dx),
    );
  });
}
