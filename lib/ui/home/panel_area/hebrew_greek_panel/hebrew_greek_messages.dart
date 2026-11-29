import 'package:gbt/ui/messaging/user_message.dart';

sealed class HebrewGreekMessage extends UserMessage {
  const HebrewGreekMessage();
}

final class VerseCopied extends HebrewGreekMessage {
  const VerseCopied();

  @override
  String get semanticId => 'hebrew_greek.verse_copied';
}
