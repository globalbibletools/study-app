import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:material_ui/material_ui.dart';

class GlossLanguageSection extends StatelessWidget {
  const GlossLanguageSection({
    super.key,
    required this.currentLanguageName,
    required this.glossResources,
    required this.onSelected,
  });

  final String currentLanguageName;
  final List<Resource> glossResources;
  final ValueChanged<String> onSelected;

  Future<void> _chooseGlossLanguage(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final textStyle = Theme.of(context).textTheme.bodyLarge;

    final selected = await showDialog<Resource>(
      context: context,
      builder: (BuildContext context) {
        return SimpleDialog(
          title: Text(l10n.glossLanguage),
          children: glossResources.map((resource) {
            return SimpleDialogOption(
              onPressed: () => Navigator.pop(context, resource),
              child: Text(resource.resourceName, style: textStyle),
            );
          }).toList(),
        );
      },
    );

    if (selected == null) return;
    onSelected(selected.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return ListTile(
      title: Text(l10n.glossLanguage),
      trailing: Text(
        currentLanguageName,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      onTap: () {
        _chooseGlossLanguage(context);
      },
    );
  }
}
