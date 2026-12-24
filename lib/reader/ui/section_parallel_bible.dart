import 'package:gbt/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class ParallelBibleSection extends StatelessWidget {
  const ParallelBibleSection({
    super.key,
    required this.enabled,
    required this.onChanged,
  });

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return SwitchListTile(
      title: Text(l10n.parallelBible),
      value: enabled,
      onChanged: onChanged,
    );
  }
}
