import 'package:gbt/app/navigation.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/domains/resources/cancel_token.dart';
import 'package:gbt/domains/resources/resource_acquisition.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/features/downloads/components/download_progress_dialog.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:material_ui/material_ui.dart';

Future<ResourceAcquisitionOutcome> showResourceAcquisitionUi(
  ResourceAcquisitionRequest request,
) async {
  final navigatorContext = rootNavigatorKey.currentContext;
  if (navigatorContext == null) return ResourceAcquisitionOutcome.failed;
  final l10n = AppLocalizations.of(navigatorContext)!;

  final shouldDownload =
      await showDialog<bool>(
        context: navigatorContext,
        barrierDismissible: false,
        builder: (context) => ResourceDownloadPromptDialog(request: request),
      ) ??
      false;
  if (!shouldDownload) return ResourceAcquisitionOutcome.declined;
  if (!navigatorContext.mounted) return ResourceAcquisitionOutcome.declined;

  try {
    await DownloadProgressDialog.show(
      context: navigatorContext,
      task: request.download,
    );
    return ResourceAcquisitionOutcome.acquired;
  } on DownloadCanceledException {
    return ResourceAcquisitionOutcome.declined;
  } catch (e) {
    getIt<MessengerViewModel>().showError('${l10n.downloadFailed}: $e');
    return ResourceAcquisitionOutcome.failed;
  }
}

class ResourceDownloadPromptDialog extends StatelessWidget {
  const ResourceDownloadPromptDialog({super.key, required this.request});

  final ResourceAcquisitionRequest request;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final name = request.displayName ?? request.id;
    final sizeBytes = request.sizeBytes;
    final message = sizeBytes == null
        ? l10n.downloadResourcePromptNoSize(name)
        : l10n.downloadResourcePrompt(name, _formatSize(sizeBytes));

    return AlertDialog(
      content: Text(message),
      actions: [
        Button.ghost(
          text: l10n.cancel,
          onPressed: () => Navigator.pop(context, false),
        ),
        Button.filled(
          text: l10n.download,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    );
  }
}

String _formatSize(int bytes) {
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  if (bytes >= 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '$bytes B';
}
