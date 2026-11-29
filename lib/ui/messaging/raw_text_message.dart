import 'package:gbt/ui/messaging/user_message.dart';

final class RawTextMessage extends UserMessage {
  const RawTextMessage(this.text);

  final String text;

  @override
  String get semanticId => text;
}
