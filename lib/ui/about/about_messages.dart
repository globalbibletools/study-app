import 'package:gbt/ui/messaging/user_message.dart';

sealed class AboutMessage extends UserMessage {
  const AboutMessage();
}

final class EmailCopied extends AboutMessage {
  const EmailCopied();

  @override
  String get semanticId => 'about.email_copied';
}
