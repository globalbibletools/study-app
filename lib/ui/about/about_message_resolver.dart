import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/ui/about/about_messages.dart';
import 'package:gbt/ui/messaging/message_resolver.dart';

String resolveAboutMessage(AppLocalizations l10n, AboutMessage message) =>
    switch (message) {
      EmailCopied() => l10n.emailCopied,
    };

final MessageResolver aboutMessageResolver = resolverFor<AboutMessage>(
  resolveAboutMessage,
);
