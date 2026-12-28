import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/resources/cancel_token.dart';
import 'package:gbt/features/downloads/components/download_progress_dialog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<({Future<void> future})> showDialog(
    WidgetTester tester,
    Future<void> task,
  ) async {
    late Future<void> showFuture;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              showFuture = DownloadProgressDialog.show(
                context: context,
                task: (progress, token) => task,
              );
            },
            child: const Text('start'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('start'));
    await tester.pumpAndSettle();
    return (future: showFuture);
  }

  testWidgets('cancel is reported when the task still completes', (
    tester,
  ) async {
    final task = Completer<void>();
    final showFuture = (await showDialog(tester, task.future)).future;

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    final canceled = expectLater(
      showFuture,
      throwsA(isA<DownloadCanceledException>()),
    );
    task.complete();
    await canceled;
  });

  testWidgets('successful task completes without canceling', (tester) async {
    final task = Completer<void>();
    final showFuture = (await showDialog(tester, task.future)).future;

    task.complete();
    await showFuture;
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.close), findsNothing);
  });
}
