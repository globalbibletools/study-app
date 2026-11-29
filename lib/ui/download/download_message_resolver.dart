import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/ui/download/download_messages.dart';
import 'package:gbt/ui/messaging/message_resolver.dart';

String resolveDownloadMessage(AppLocalizations l10n, DownloadMessage message) =>
    switch (message) {
      DownloadFailed(:final error) => '${l10n.downloadFailed}: $error',
      DownloadError(:final error) => l10n.errorMessage(error.toString()),
    };

final MessageResolver downloadMessageResolver = resolverFor<DownloadMessage>(
  resolveDownloadMessage,
);
