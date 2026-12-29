import 'dart:async';

import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:material_ui/material_ui.dart';

class VerseLayoutSection extends StatefulWidget {
  const VerseLayoutSection({super.key});

  @override
  State<VerseLayoutSection> createState() => _VerseLayoutSectionState();
}

class _VerseLayoutSectionState extends State<VerseLayoutSection> {
  final _settings = getIt<SettingsRepository>();

  Future<void> _chooseVerseLayout(
    BuildContext context,
    VerseLayout verseLayout,
  ) async {
    final l10n = AppLocalizations.of(context)!;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: SegmentedButton<VerseLayout>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment<VerseLayout>(
              value: VerseLayout.paragraph,
              label: Text(l10n.paragraph),
            ),
            ButtonSegment<VerseLayout>(
              value: VerseLayout.versePerLine,
              label: Text(l10n.versePerLine),
            ),
          ],
          selected: {verseLayout},
          onSelectionChanged: (Set<VerseLayout> selection) {
            unawaited(_settings.verseLayout.set(selection.first));
            Navigator.of(context).pop();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return ValueListenableBuilder<VerseLayout>(
      valueListenable: _settings.verseLayout,
      builder: (context, verseLayout, _) {
        return ListTile(
          title: Text(l10n.verseLayout),
          subtitle: Text(
            verseLayout == VerseLayout.versePerLine
                ? l10n.versePerLine
                : l10n.paragraph,
          ),
          onTap: () {
            _chooseVerseLayout(context, verseLayout);
          },
        );
      },
    );
  }
}
