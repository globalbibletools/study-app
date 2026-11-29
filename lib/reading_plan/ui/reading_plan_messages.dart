import 'package:gbt/ui/messaging/user_message.dart';

sealed class ReadingPlanMessage extends UserMessage {
  const ReadingPlanMessage();
}

final class ReadingPlanLoadFailed extends ReadingPlanMessage {
  const ReadingPlanLoadFailed();

  @override
  String get semanticId => 'reading_plan.load_failed';
}

final class ReadingPlanError extends ReadingPlanMessage {
  const ReadingPlanError(this.error);

  final Object error;

  @override
  String get semanticId => 'reading_plan.error';
}

final class BackupCreated extends ReadingPlanMessage {
  const BackupCreated(this.path);

  final String path;

  @override
  String get semanticId => 'reading_plan.backup_created';
}

final class BackupExported extends ReadingPlanMessage {
  const BackupExported(this.path);

  final String path;

  @override
  String get semanticId => 'reading_plan.backup_exported';
}

final class BackupImported extends ReadingPlanMessage {
  const BackupImported(this.name);

  final String name;

  @override
  String get semanticId => 'reading_plan.backup_imported';
}

final class BackupRestored extends ReadingPlanMessage {
  const BackupRestored(this.name);

  final String name;

  @override
  String get semanticId => 'reading_plan.backup_restored';
}
