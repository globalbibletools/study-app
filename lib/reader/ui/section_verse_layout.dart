import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:material_ui/material_ui.dart';

class VerseLayoutSection extends StatelessWidget {
  const VerseLayoutSection({
    super.key,
    required this.verseLayout,
    required this.onChanged,
  });

  final VerseLayout verseLayout;
  final ValueChanged<VerseLayout> onChanged;

  Future<void> _chooseVerseLayout(BuildContext context) async {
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
            onChanged(selection.first);
            Navigator.of(context).pop();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return ListTile(
      title: Text(l10n.verseLayout),
      subtitle: Text(
        verseLayout == VerseLayout.versePerLine
            ? l10n.versePerLine
            : l10n.paragraph,
      ),
      onTap: () {
        _chooseVerseLayout(context);
      },
    );
  }
}
