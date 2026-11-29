import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/ui/home/panel_area/hebrew_greek_panel/hebrew_greek_messages.dart';
import 'package:gbt/ui/messaging/message_resolver.dart';

String resolveHebrewGreekMessage(
  AppLocalizations l10n,
  HebrewGreekMessage message,
) => switch (message) {
  VerseCopied() => l10n.verseCopied,
};

final MessageResolver hebrewGreekMessageResolver =
    resolverFor<HebrewGreekMessage>(resolveHebrewGreekMessage);
