import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/design/components/nested_navigator.dart';
import 'package:material_ui/material_ui.dart';

class _InnerRoot extends StatelessWidget {
  const _InnerRoot({this.onGuardBlocked});

  final VoidCallback? onGuardBlocked;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('inner root'),
          Builder(
            builder: (innerContext) => TextButton(
              onPressed: () => Navigator.of(innerContext).push(
                MaterialPageRoute<void>(
                  builder: (_) => _InnerRoute(onGuardBlocked: onGuardBlocked),
                ),
              ),
              child: const Text('push inner route'),
            ),
          ),
        ],
      ),
    );
  }
}

class _InnerRoute extends StatelessWidget {
  const _InnerRoute({this.onGuardBlocked});

  final VoidCallback? onGuardBlocked;

  @override
  Widget build(BuildContext context) {
    if (onGuardBlocked == null) {
      return const Center(child: Text('inner route'));
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) onGuardBlocked!();
      },
      child: const Center(child: Text('guarded route')),
    );
  }
}

Widget _buildApp({VoidCallback? onGuardBlocked}) {
  return MaterialApp(
    theme: ThemeData(platform: TargetPlatform.android),
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => ModalBottomSheet.show<void>(
              context,
              builder: (_) => NestedNavigator(
                child: _InnerRoot(onGuardBlocked: onGuardBlocked),
              ),
            ),
            child: const Text('open sheet'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _openSheet(
  WidgetTester tester, {
  VoidCallback? onGuardBlocked,
}) async {
  await tester.pumpWidget(_buildApp(onGuardBlocked: onGuardBlocked));
  await tester.tap(find.text('open sheet'));
  await tester.pumpAndSettle();
  expect(find.text('inner root'), findsOneWidget);
}

Future<void> _pushInnerRoute(WidgetTester tester) async {
  await tester.tap(find.text('push inner route'));
  await tester.pumpAndSettle();
}

Future<void> _sendBackGesture(
  WidgetTester tester,
  String method, [
  Map<String, Object?>? arguments,
]) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.backGesture.name,
    SystemChannels.backGesture.codec.encodeMethodCall(
      MethodCall(method, arguments),
    ),
    (_) {},
  );
  await tester.pump();
}

void main() {
  testWidgets('classic back with an inner route pops the inner route', (
    tester,
  ) async {
    await _openSheet(tester);
    await _pushInnerRoute(tester);
    expect(find.text('inner route'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('inner route'), findsNothing);
    expect(find.text('inner root'), findsOneWidget);
    expect(find.byType(ModalBottomSheet), findsOneWidget);
  });

  testWidgets('classic back at the inner root closes the sheet', (
    tester,
  ) async {
    await _openSheet(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(ModalBottomSheet), findsNothing);
    expect(find.text('inner root'), findsNothing);
    expect(find.text('open sheet'), findsOneWidget);
  });

  testWidgets('classic back on a guarded inner route keeps the sheet open', (
    tester,
  ) async {
    var guardBlocked = 0;
    await _openSheet(tester, onGuardBlocked: () => guardBlocked++);
    await _pushInnerRoute(tester);
    expect(find.text('guarded route'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(guardBlocked, 1);
    expect(find.text('guarded route'), findsOneWidget);
    expect(find.byType(ModalBottomSheet), findsOneWidget);
  });

  testWidgets('predictive back with an inner route pops the inner route', (
    tester,
  ) async {
    await _openSheet(tester);
    await _pushInnerRoute(tester);
    expect(find.text('inner route'), findsOneWidget);

    await _sendBackGesture(tester, 'startBackGesture', {
      'touchOffset': [5.0, 300.0],
      'progress': 0.0,
      'swipeEdge': 0,
    });
    await _sendBackGesture(tester, 'updateBackGestureProgress', {
      'touchOffset': [100.0, 300.0],
      'progress': 0.5,
      'swipeEdge': 0,
    });
    await _sendBackGesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();

    expect(find.text('inner route'), findsNothing);
    expect(find.text('inner root'), findsOneWidget);
    expect(find.byType(ModalBottomSheet), findsOneWidget);
  });

  testWidgets('predictive back at the inner root closes the sheet', (
    tester,
  ) async {
    await _openSheet(tester);

    await _sendBackGesture(tester, 'startBackGesture', {
      'touchOffset': [5.0, 300.0],
      'progress': 0.0,
      'swipeEdge': 0,
    });
    await _sendBackGesture(tester, 'updateBackGestureProgress', {
      'touchOffset': [100.0, 300.0],
      'progress': 0.5,
      'swipeEdge': 0,
    });
    await _sendBackGesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();

    expect(find.byType(ModalBottomSheet), findsNothing);
    expect(find.text('inner root'), findsNothing);
    expect(find.text('open sheet'), findsOneWidget);
  });
}
