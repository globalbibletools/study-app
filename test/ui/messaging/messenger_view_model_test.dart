import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/ui/messaging/ephemeral_message.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:gbt/ui/messaging/user_message.dart';

sealed class _TestMessage extends UserMessage {
  const _TestMessage();
}

final class _FirstMessage extends _TestMessage {
  const _FirstMessage();

  @override
  String get semanticId => 'test.first';
}

final class _SecondMessage extends _TestMessage {
  const _SecondMessage();

  @override
  String get semanticId => 'test.second';
}

void main() {
  MessengerViewModel newViewModel() {
    final viewModel = MessengerViewModel();
    addTearDown(viewModel.dispose);
    return viewModel;
  }

  testWidgets('shows exactly one message at a time and queues the rest', (
    tester,
  ) async {
    final viewModel = newViewModel();

    viewModel.showInfo('first');
    viewModel.showSuccess('second');

    expect(viewModel.visibleMessage?.semanticId, 'first');
    expect(viewModel.pendingMessages.map((m) => m.semanticId), ['second']);

    viewModel.dismissVisible();

    expect(viewModel.visibleMessage?.semanticId, 'second');
    expect(viewModel.pendingMessages, isEmpty);
  });

  testWidgets('orders the queue by severity, then by arrival', (tester) async {
    final viewModel = newViewModel();

    viewModel.showInfo('visible');
    viewModel.showSuccess('success-1');
    viewModel.showInfo('info-1');
    viewModel.showWarning('warning');
    viewModel.showSuccess('success-2');
    viewModel.showError('error');

    expect(viewModel.visibleMessage?.semanticId, 'visible');

    viewModel.dismissVisible();
    expect(viewModel.visibleMessage?.semanticId, 'error');

    viewModel.dismissVisible();
    expect(viewModel.visibleMessage?.semanticId, 'warning');

    viewModel.dismissVisible();
    expect(viewModel.visibleMessage?.semanticId, 'success-1');

    viewModel.dismissVisible();
    expect(viewModel.visibleMessage?.semanticId, 'success-2');

    viewModel.dismissVisible();
    expect(viewModel.visibleMessage?.semanticId, 'info-1');
  });

  testWidgets('a higher priority message does not preempt the visible one', (
    tester,
  ) async {
    final viewModel = newViewModel();

    viewModel.showSuccess('already showing');
    viewModel.showError('urgent');

    expect(viewModel.visibleMessage?.semanticId, 'already showing');
    expect(viewModel.pendingMessages.single.semanticId, 'urgent');

    viewModel.dismissVisible();

    expect(viewModel.visibleMessage?.semanticId, 'urgent');
  });

  testWidgets('auto-dismisses after each severity visibility timeout', (
    tester,
  ) async {
    final cases = <MessageSeverity, void Function(MessengerViewModel, String)>{
      MessageSeverity.info: (vm, text) => vm.showInfo(text),
      MessageSeverity.success: (vm, text) => vm.showSuccess(text),
      MessageSeverity.warning: (vm, text) => vm.showWarning(text),
      MessageSeverity.error: (vm, text) => vm.showError(text),
    };

    for (final entry in cases.entries) {
      final viewModel = MessengerViewModel();
      final timeout = entry.key.visibilityTimeout;
      entry.value(viewModel, entry.key.name);

      await tester.pump(timeout - const Duration(milliseconds: 1));
      expect(
        viewModel.visibleMessage,
        isNotNull,
        reason: '${entry.key.name} should still be visible',
      );

      await tester.pump(const Duration(milliseconds: 1));
      expect(
        viewModel.visibleMessage,
        isNull,
        reason: '${entry.key.name} should have auto-dismissed',
      );

      viewModel.dispose();
    }
  });

  testWidgets('manual dismissal advances to the next queued message', (
    tester,
  ) async {
    final viewModel = newViewModel();

    viewModel.showInfo('first');
    viewModel.showSuccess('second');

    viewModel.dismissVisible();

    expect(viewModel.visibleMessage?.semanticId, 'second');
    expect(viewModel.visibleMessage?.severity, MessageSeverity.success);

    viewModel.dismissVisible();

    expect(viewModel.visibleMessage, isNull);
    expect(viewModel.pendingMessages, isEmpty);
  });

  testWidgets('coalesces a visible duplicate and restarts its timer', (
    tester,
  ) async {
    final viewModel = newViewModel();

    final firstId = viewModel.showError('same message');
    await tester.pump(const Duration(seconds: 7));

    final secondId = viewModel.showError('same message');

    expect(secondId, firstId);
    expect(viewModel.visibleMessage?.semanticId, 'same message');
    expect(viewModel.pendingMessages, isEmpty);

    await tester.pump(const Duration(seconds: 7));
    expect(viewModel.visibleMessage, isNotNull);

    await tester.pump(const Duration(seconds: 1));
    expect(viewModel.visibleMessage, isNull);
  });

  testWidgets('coalesces a queued duplicate without adding another entry', (
    tester,
  ) async {
    final viewModel = newViewModel();

    viewModel.showError('visible');
    final firstId = viewModel.showWarning('duplicate');
    final secondId = viewModel.showWarning('duplicate');

    expect(secondId, firstId);
    expect(viewModel.pendingMessages.length, 1);

    viewModel.dismissVisible();

    expect(viewModel.visibleMessage?.semanticId, 'duplicate');
    expect(viewModel.pendingMessages, isEmpty);
  });

  testWidgets('only the visible message has a running timer', (tester) async {
    final viewModel = newViewModel();

    viewModel.showError('visible');
    viewModel.showWarning('queued');

    await tester.pump(const Duration(seconds: 6));

    expect(viewModel.visibleMessage?.semanticId, 'visible');
    expect(viewModel.pendingMessages.single.semanticId, 'queued');

    viewModel.dismissVisible();
    expect(viewModel.visibleMessage?.semanticId, 'queued');

    await tester.pump(const Duration(seconds: 4));
    expect(viewModel.visibleMessage, isNotNull);

    await tester.pump(const Duration(seconds: 1));
    expect(viewModel.visibleMessage, isNull);
  });

  testWidgets('dispose cancels the visible timer and clears state', (
    tester,
  ) async {
    final viewModel = MessengerViewModel();

    viewModel.showError('visible');
    viewModel.showInfo('queued');
    viewModel.dispose();

    await tester.pump(const Duration(seconds: 20));
  });

  testWidgets('shows typed messages and keeps their payload', (tester) async {
    final viewModel = newViewModel();

    viewModel.showErrorMessage(const _FirstMessage());

    final message = viewModel.visibleMessage;
    expect(message?.message, isA<_FirstMessage>());
    expect(message?.semanticId, 'test.first');
    expect(message?.severity, MessageSeverity.error);
  });

  testWidgets('coalesces typed messages by severity and semantic id', (
    tester,
  ) async {
    final viewModel = newViewModel();

    final firstId = viewModel.showErrorMessage(const _FirstMessage());
    await tester.pump(const Duration(seconds: 7));

    final secondId = viewModel.showErrorMessage(const _FirstMessage());

    expect(secondId, firstId);
    expect(viewModel.visibleMessage?.semanticId, 'test.first');
    expect(viewModel.pendingMessages, isEmpty);

    await tester.pump(const Duration(seconds: 7));
    expect(viewModel.visibleMessage, isNotNull);

    await tester.pump(const Duration(seconds: 1));
    expect(viewModel.visibleMessage, isNull);
  });

  testWidgets('typed messages with different ids do not coalesce', (
    tester,
  ) async {
    final viewModel = newViewModel();

    viewModel.showErrorMessage(const _FirstMessage());
    viewModel.showErrorMessage(const _SecondMessage());

    expect(viewModel.visibleMessage?.semanticId, 'test.first');
    expect(viewModel.pendingMessages.single.semanticId, 'test.second');
  });

  testWidgets('the same typed id at another severity does not coalesce', (
    tester,
  ) async {
    final viewModel = newViewModel();

    viewModel.showErrorMessage(const _FirstMessage());
    viewModel.showWarningMessage(const _FirstMessage());

    expect(viewModel.visibleMessage?.severity, MessageSeverity.error);
    expect(viewModel.pendingMessages.single.severity, MessageSeverity.warning);
  });
}
