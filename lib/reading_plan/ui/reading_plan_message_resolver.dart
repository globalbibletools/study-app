import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reading_plan/ui/reading_plan_messages.dart';
import 'package:gbt/ui/messaging/message_resolver.dart';

String resolveReadingPlanMessage(
  AppLocalizations l10n,
  ReadingPlanMessage message,
) => switch (message) {
  ReadingPlanLoadFailed() => l10n.errorLoadingContent,
  ReadingPlanError(:final error) => l10n.errorMessage(error.toString()),
  BackupCreated(:final path) => l10n.backupCreated(path),
  BackupExported(:final path) => l10n.backupExported(path),
  BackupImported(:final name) => l10n.backupImported(name),
  BackupRestored(:final name) => l10n.backupRestored(name),
};

final MessageResolver readingPlanMessageResolver =
    resolverFor<ReadingPlanMessage>(resolveReadingPlanMessage);
