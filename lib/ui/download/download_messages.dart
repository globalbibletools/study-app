import 'package:gbt/ui/messaging/user_message.dart';

sealed class DownloadMessage extends UserMessage {
  const DownloadMessage();
}

final class DownloadFailed extends DownloadMessage {
  const DownloadFailed(this.error);

  final Object error;

  @override
  String get semanticId => 'download.failed';
}

final class DownloadError extends DownloadMessage {
  const DownloadError(this.error);

  final Object error;

  @override
  String get semanticId => 'download.error';
}
