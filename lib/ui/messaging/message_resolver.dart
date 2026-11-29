import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/ui/messaging/user_message.dart';

typedef MessageResolver =
    String? Function(AppLocalizations l10n, UserMessage message);

MessageResolver resolverFor<T extends UserMessage>(
  String Function(AppLocalizations l10n, T message) resolve,
) {
  return (l10n, message) => message is T ? resolve(l10n, message) : null;
}
