import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/elements/Spinner.dart';
import 'package:gbt/design/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      theme: lightTheme,
      home: Scaffold(body: Center(child: child)),
    );
  }

  testWidgets('uses the shared size, stroke, and theme color by default', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const Spinner()));

    expect(tester.getSize(find.byType(Spinner)), const Size(18, 18));
    final indicator = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(indicator.strokeWidth, 2);
    expect(indicator.color, lightTheme.colorScheme.primary);
  });

  testWidgets('allows overriding size, stroke width, and color', (
    tester,
  ) async {
    const color = Color(0xFF123456);
    await tester.pumpWidget(
      wrap(const Spinner(size: 24, strokeWidth: 3, color: color)),
    );

    expect(tester.getSize(find.byType(Spinner)), const Size(24, 24));
    final indicator = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(indicator.strokeWidth, 3);
    expect(indicator.color, color);
  });
}
