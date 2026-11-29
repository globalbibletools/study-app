import 'package:gbt/ui/messaging/ephemeral_message.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:gbt/ui/messaging/raw_text_message.dart';
import 'package:gbt/ui/messaging/user_message.dart';

class FakeMessengerViewModel extends MessengerViewModel {
  final List<({MessageSeverity severity, UserMessage message})> messages = [];

  @override
  String showInfo(String text) =>
      _show(MessageSeverity.info, RawTextMessage(text), super.showInfo(text));

  @override
  String showSuccess(String text) => _show(
    MessageSeverity.success,
    RawTextMessage(text),
    super.showSuccess(text),
  );

  @override
  String showWarning(String text) => _show(
    MessageSeverity.warning,
    RawTextMessage(text),
    super.showWarning(text),
  );

  @override
  String showError(String text) =>
      _show(MessageSeverity.error, RawTextMessage(text), super.showError(text));

  @override
  String showInfoMessage(UserMessage message) =>
      _show(MessageSeverity.info, message, super.showInfoMessage(message));

  @override
  String showSuccessMessage(UserMessage message) => _show(
    MessageSeverity.success,
    message,
    super.showSuccessMessage(message),
  );

  @override
  String showWarningMessage(UserMessage message) => _show(
    MessageSeverity.warning,
    message,
    super.showWarningMessage(message),
  );

  @override
  String showErrorMessage(UserMessage message) =>
      _show(MessageSeverity.error, message, super.showErrorMessage(message));

  String _show(MessageSeverity severity, UserMessage message, String id) {
    messages.add((severity: severity, message: message));
    return id;
  }
}
