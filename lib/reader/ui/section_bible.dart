import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:material_ui/material_ui.dart';

class BibleSection extends StatelessWidget {
  const BibleSection({
    super.key,
    required this.currentBibleName,
    required this.bibleResources,
    required this.onSelected,
  });

  final String currentBibleName;
  final List<Resource> bibleResources;
  final ValueChanged<String> onSelected;

  Future<void> _chooseBible(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final textStyle = Theme.of(context).textTheme.bodyLarge;

    final selected = await showDialog<Resource>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.bibleTranslation),
        children: bibleResources.map((resource) {
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(context, resource),
            child: Text(resource.resourceName, style: textStyle),
          );
        }).toList(),
      ),
    );

    if (selected == null) return;
    onSelected(selected.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return ListTile(
      title: Text(l10n.bibleTranslation),
      trailing: Text(
        currentBibleName,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      onTap: () {
        _chooseBible(context);
      },
    );
  }
}
