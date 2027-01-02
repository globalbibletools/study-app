import 'package:gbt/domains/changelog/changelog_entry.dart';
import 'package:gbt/domains/changelog/changelog_repository.dart';
import 'package:gbt/features/changelog/views/changelog_view.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/logging/log.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:material_ui/material_ui.dart';

class ChangelogDialog extends StatelessWidget {
  const ChangelogDialog({super.key, required this.entry});

  final ChangelogEntry entry;

  static Future<void> showOnStartup(BuildContext context) async {
    final changelogRepository = getIt<ChangelogRepository>();
    final locale = Localizations.localeOf(context);

    ChangelogEntry? entry;
    try {
      entry = await changelogRepository.latestUnseenMajor(locale);
    } catch (err, stack) {
      error(
        'Failed to load changelog on startup',
        error: err,
        stackTrace: stack,
      );
      return;
    }

    if (entry == null || !context.mounted) return;
    final unseenEntry = entry;

    final readChangelog = await showDialog<bool>(
      context: context,
      builder: (_) => ChangelogDialog(entry: unseenEntry),
    );

    if (readChangelog == true) {
      if (!context.mounted) return;
      await ChangelogView.navigateTo(context);
    } else {
      await changelogRepository.markLatestSeen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.whatsNew),
          Text(entry.version, style: textTheme.bodyMedium),
        ],
      ),
      content: Text(entry.summary!),
      actions: [
        Button.ghost(
          text: l10n.dismiss,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        Button.filled(
          text: l10n.readChangelog,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}
