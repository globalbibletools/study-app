import 'package:gbt/ui/messaging/user_message.dart';

sealed class ChangelogMessage extends UserMessage {
  const ChangelogMessage();
}

final class ChangelogLoadFailed extends ChangelogMessage {
  const ChangelogLoadFailed();

  @override
  String get semanticId => 'changelog.load_failed';
}
