import 'package:gbt/ui/messaging/user_message.dart';

sealed class LogExportMessage extends UserMessage {
  const LogExportMessage();
}

final class NoLogsToExport extends LogExportMessage {
  const NoLogsToExport();

  @override
  String get semanticId => 'logs.none_to_export';
}

final class LogsExported extends LogExportMessage {
  const LogsExported();

  @override
  String get semanticId => 'logs.exported';
}

final class LogExportFailed extends LogExportMessage {
  const LogExportFailed();

  @override
  String get semanticId => 'logs.export_failed';
}
