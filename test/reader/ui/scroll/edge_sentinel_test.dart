import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/reader/ui/scroll/edge_sentinel.dart';

void main() {
  group('edgeLoadThreshold', () {
    test('floors at 600 for small viewports', () {
      expect(edgeLoadThreshold(200), 600);
      expect(edgeLoadThreshold(400), 600);
    });

    test('scales at 1.5x for large viewports', () {
      expect(edgeLoadThreshold(1000), 1500);
    });
  });

  group('edgeGapToViewport', () {
    test('leading gap measures from the content start', () {
      // The leading edge sits 500px above the zero offset; the viewport top
      // is scrolled 50px past it.
      expect(
        edgeGapToViewport(
          edge: WindowEdge.leading,
          viewportPixels: -50,
          precedingScrollExtent: 500,
          viewportMainAxisExtent: 200,
        ),
        450,
      );
      expect(
        edgeGapToViewport(
          edge: WindowEdge.leading,
          viewportPixels: 0,
          precedingScrollExtent: 0,
          viewportMainAxisExtent: 200,
        ),
        0,
      );
    });

    test('trailing gap measures from the viewport bottom', () {
      expect(
        edgeGapToViewport(
          edge: WindowEdge.trailing,
          viewportPixels: 0,
          precedingScrollExtent: 1000,
          viewportMainAxisExtent: 300,
        ),
        700,
      );
      expect(
        edgeGapToViewport(
          edge: WindowEdge.trailing,
          viewportPixels: 200,
          precedingScrollExtent: 300,
          viewportMainAxisExtent: 300,
        ),
        -200,
      );
    });
  });

  test('near is inclusive of the threshold', () {
    expect(isEdgeNearViewport(600, 400), isTrue);
    expect(isEdgeNearViewport(600.1, 400), isFalse);
    expect(isEdgeNearViewport(-200, 400), isTrue);
  });

  testWidgets('sentinels report near edges once per gap', (tester) async {
    final fired = <WindowEdge>[];

    Future<void> pumpViewport() => tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: double.infinity,
            height: 200,
            child: CustomScrollView(
              slivers: [
                EdgeSentinelSliver(
                  edge: WindowEdge.leading,
                  onNearViewport: fired.add,
                ),
                const SliverToBoxAdapter(
                  child: SizedBox(width: double.infinity, height: 1000),
                ),
                EdgeSentinelSliver(
                  edge: WindowEdge.trailing,
                  onNearViewport: fired.add,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    void jumpTo(double pixels) => tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position
        .jumpTo(pixels);

    // Threshold is max(200 * 1.5, 600) = 600. At the top the leading edge
    // is visible; the trailing content ends 800 beyond the viewport.
    await pumpViewport();
    expect(fired, [WindowEdge.leading]);

    // Both gaps stay near while scrolling within the threshold; each new
    // gap reports once.
    jumpTo(300);
    await tester.pump();
    expect(fired, [
      WindowEdge.leading,
      WindowEdge.leading,
      WindowEdge.trailing,
    ]);

    // A resting viewport does not re-report.
    await tester.pump();
    expect(fired, hasLength(3));

    // Returning to the top changes the leading gap, which reports again.
    jumpTo(0);
    await tester.pump();
    expect(fired, [
      WindowEdge.leading,
      WindowEdge.leading,
      WindowEdge.trailing,
      WindowEdge.leading,
    ]);

    // Past the threshold the leading edge stops reporting; the visible
    // trailing edge reports for its new gap.
    jumpTo(650);
    await tester.pump();
    expect(fired, [
      WindowEdge.leading,
      WindowEdge.leading,
      WindowEdge.trailing,
      WindowEdge.leading,
      WindowEdge.trailing,
    ]);
  });
}
