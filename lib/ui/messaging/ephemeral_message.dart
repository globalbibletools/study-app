import 'package:gbt/ui/messaging/user_message.dart';

enum MessageSeverity {
  info(0),
  success(1),
  warning(2),
  error(3);

  const MessageSeverity(this.priority);

  final int priority;

  Duration get visibilityTimeout => switch (this) {
    MessageSeverity.info => const Duration(seconds: 3),
    MessageSeverity.success => const Duration(seconds: 3),
    MessageSeverity.warning => const Duration(seconds: 5),
    MessageSeverity.error => const Duration(seconds: 8),
  };
}

class EphemeralMessage {
  const EphemeralMessage({
    required this.id,
    required this.severity,
    required this.message,
  });

  final String id;
  final MessageSeverity severity;
  final UserMessage message;

  String get semanticId => message.semanticId;

  @override
  String toString() => 'EphemeralMessage($id, ${severity.name}, "$semanticId")';

  bool matches(MessageSeverity severity, String semanticId) {
    return this.severity == severity && this.semanticId == semanticId;
  }
}
