import 'package:material_ui/material_ui.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/typography.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/services/service_locator.dart';

class FontSizeSection extends StatefulWidget {
  const FontSizeSection({super.key});

  @override
  State<FontSizeSection> createState() => _FontSizeSectionState();
}

class _FontSizeSectionState extends State<FontSizeSection> {
  final _settings = getIt<UserSettings>();

  double get minFontSize => 10;
  double get maxFontSize => 60;

  double get hebrewTextSize =>
      (_settings.baseFontSize * _settings.hebrewFontScale).roundToDouble();

  Future<void> setHebrewTextSize(double fontSize) async {
    final scale = fontSize / _settings.baseFontSize;
    await _settings.setHebrewFontScale(scale);
    setState(() {});
  }

  double get greekTextSize =>
      (_settings.baseFontSize * _settings.greekFontScale).roundToDouble();

  Future<void> setGreekTextSize(double fontSize) async {
    final scale = fontSize / _settings.baseFontSize;
    await _settings.setGreekFontScale(scale);
    setState(() {});
  }

  double get bibleTextSize =>
      (_settings.baseFontSize * _settings.bibleFontScale).roundToDouble();

  Future<void> setBibleTextSize(double fontSize) async {
    final scale = fontSize / _settings.baseFontSize;
    await _settings.setBibleFontScale(scale);
    setState(() {});
  }

  double get _lexiconBaseFontSize => TypeScale.textTheme.bodyMedium!.fontSize!;

  double get lexiconTextSize =>
      (_lexiconBaseFontSize * _settings.wordDetailsFontScale).roundToDouble();

  Future<void> setLexiconTextSize(double fontSize) async {
    final scale = fontSize / _lexiconBaseFontSize;
    await _settings.setWordDetailsFontScale(scale);
    setState(() {});
  }

  Future<void> _editFontSize({
    required double currentValue,
    required String previewText,
    required Future<void> Function(double) onSave,
  }) async {
    final value = await _showFontSizeDialog(
      context,
      currentValue: currentValue,
      previewText: previewText,
    );
    if (value == null || value == currentValue) return;
    await onSave(value);
  }

  Future<double?> _showFontSizeDialog(
    BuildContext context, {
    required double currentValue,
    required String previewText,
  }) {
    return showDialog<double>(
      context: context,
      builder: (context) {
        var value = currentValue;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final l10n = AppLocalizations.of(context)!;
            return AlertDialog(
              content: SizedBox(
                height: 150,
                child: Column(
                  children: [
                    const Spacer(),
                    Text(previewText, style: TextStyle(fontSize: value)),
                    const Spacer(),
                    Slider(
                      value: value,
                      min: minFontSize,
                      max: maxFontSize,
                      divisions: (maxFontSize - minFontSize).toInt(),
                      label: value.toStringAsFixed(1),
                      onChanged: (newValue) {
                        setDialogState(() {
                          value = newValue;
                        });
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                Button.ghost(
                  text: l10n.cancel,
                  onPressed: () => Navigator.pop(context),
                ),
                Button.filled(
                  text: l10n.save,
                  onPressed: () => Navigator.pop(context, value),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return ExpansionTile(
      title: Text(l10n.textSize),
      children: [
        ListTile(
          title: Text(l10n.hebrewTextSize),
          trailing: Text('${hebrewTextSize.toInt()}'),
          contentPadding: const EdgeInsets.only(left: 32, right: 16),
          onTap: () {
            _editFontSize(
              previewText: 'א',
              currentValue: hebrewTextSize,
              onSave: setHebrewTextSize,
            );
          },
        ),
        ListTile(
          title: Text(l10n.greekTextSize),
          trailing: Text('${greekTextSize.toInt()}'),
          contentPadding: const EdgeInsets.only(left: 32, right: 16),
          onTap: () {
            _editFontSize(
              previewText: 'α',
              currentValue: greekTextSize,
              onSave: setGreekTextSize,
            );
          },
        ),
        ListTile(
          title: Text(l10n.secondPanelTextSize),
          trailing: Text('${bibleTextSize.toInt()}'),
          contentPadding: const EdgeInsets.only(left: 32, right: 16),
          onTap: () {
            _editFontSize(
              previewText: 'A a',
              currentValue: bibleTextSize,
              onSave: setBibleTextSize,
            );
          },
        ),
        ListTile(
          title: Text(l10n.lexiconTextSize),
          trailing: Text('${lexiconTextSize.toInt()}'),
          contentPadding: const EdgeInsets.only(left: 32, right: 16),
          onTap: () {
            _editFontSize(
              previewText: 'A a',
              currentValue: lexiconTextSize,
              onSave: setLexiconTextSize,
            );
          },
        ),
      ],
    );
  }
}
