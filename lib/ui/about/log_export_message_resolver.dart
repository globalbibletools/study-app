import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/ui/about/log_export_messages.dart';
import 'package:gbt/ui/messaging/message_resolver.dart';

String resolveLogExportMessage(
  AppLocalizations l10n,
  LogExportMessage message,
) => switch (message) {
  NoLogsToExport() => l10n.noLogsToExport,
  LogsExported() => l10n.logsExported,
  LogExportFailed() => l10n.logExportFailed,
};

final MessageResolver logExportMessageResolver = resolverFor<LogExportMessage>(
  resolveLogExportMessage,
);
