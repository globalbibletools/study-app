import 'package:gbt/changelog/changelog_messages.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/ui/messaging/message_resolver.dart';

String resolveChangelogMessage(
  AppLocalizations l10n,
  ChangelogMessage message,
) => switch (message) {
  ChangelogLoadFailed() => l10n.errorLoadingContent,
};

final MessageResolver changelogMessageResolver = resolverFor<ChangelogMessage>(
  resolveChangelogMessage,
);
