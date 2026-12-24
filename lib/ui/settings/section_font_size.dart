import 'package:material_ui/material_ui.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/design/typography.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/services/service_locator.dart';

enum _FontSurface { hebrew, greek, bible, lexicon }

String formatFontScale(double scale) {
  final normalized = UserSettings.normalizeFontScale(scale);
  final quarterIndex =
      ((normalized - UserSettings.minFontScale) / UserSettings.fontScaleStep)
          .round();
  final digits = quarterIndex.isOdd ? 2 : 1;
  return '${normalized.toStringAsFixed(digits)}x';
}

class FontSizeSection extends StatefulWidget {
  const FontSizeSection({super.key});

  @override
  State<FontSizeSection> createState() => _FontSizeSectionState();
}

class _FontSizeSectionState extends State<FontSizeSection> {
  final _settings = getIt<UserSettings>();

  double get _hebrewScale =>
      UserSettings.normalizeFontScale(_settings.hebrewFontScale);

  double get _greekScale =>
      UserSettings.normalizeFontScale(_settings.greekFontScale);

  double get _bibleScale =>
      UserSettings.normalizeFontScale(_settings.bibleFontScale);

  double get _lexiconScale =>
      UserSettings.normalizeFontScale(_settings.wordDetailsFontScale);

  Future<void> _setHebrewScale(double scale) async {
    await _settings.setHebrewFontScale(scale);
    if (mounted) setState(() {});
  }

  Future<void> _setGreekScale(double scale) async {
    await _settings.setGreekFontScale(scale);
    if (mounted) setState(() {});
  }

  Future<void> _setBibleScale(double scale) async {
    await _settings.setBibleFontScale(scale);
    if (mounted) setState(() {});
  }

  Future<void> _setLexiconScale(double scale) async {
    await _settings.setWordDetailsFontScale(scale);
    if (mounted) setState(() {});
  }

  String _previewWord(AppLocalizations l10n, _FontSurface surface) {
    return switch (surface) {
      _FontSurface.hebrew => 'דָּבָר',
      _FontSurface.greek => 'λόγος',
      _FontSurface.bible || _FontSurface.lexicon => l10n.textSizePreviewWord,
    };
  }

  TextStyle _previewStyle(
    BuildContext context,
    _FontSurface surface,
    double scale,
  ) {
    final theme = Theme.of(context);
    final scripture =
        theme.extension<ScriptureTypography>() ?? ScriptureTypography.light;
    return switch (surface) {
      _FontSurface.hebrew || _FontSurface.greek => TypeScale.atSize(
        scripture.hebrewGreek.headlineSmall!,
        20 * scale,
      ),
      _FontSurface.bible => TypeScale.atSize(
        scripture.bible.headlineSmall!,
        20 * scale,
      ),
      _FontSurface.lexicon => TypeScale.atSize(
        theme.textTheme.bodyMedium!,
        14 * scale,
      ),
    };
  }

  Future<void> _editFontScale({
    required double currentValue,
    required _FontSurface surface,
    required Future<void> Function(double) onSave,
  }) async {
    final value = await _showFontScaleDialog(
      context,
      currentValue: currentValue,
      surface: surface,
    );
    if (value == null) return;
    final normalized = UserSettings.normalizeFontScale(value);
    if (normalized == currentValue) return;
    await onSave(normalized);
  }

  Future<double?> _showFontScaleDialog(
    BuildContext context, {
    required double currentValue,
    required _FontSurface surface,
  }) {
    return showDialog<double>(
      context: context,
      builder: (context) {
        var value = UserSettings.normalizeFontScale(currentValue);
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final l10n = AppLocalizations.of(context)!;
            return AlertDialog(
              content: SizedBox(
                height: 150,
                child: Column(
                  children: [
                    const Spacer(),
                    Text(
                      _previewWord(l10n, surface),
                      style: _previewStyle(context, surface, value),
                    ),
                    const Spacer(),
                    Slider(
                      value: value,
                      min: UserSettings.minFontScale,
                      max: UserSettings.maxFontScale,
                      divisions: UserSettings.fontScaleDivisions,
                      label: formatFontScale(value),
                      onChanged: (newValue) {
                        setDialogState(() {
                          value = UserSettings.normalizeFontScale(newValue);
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
          trailing: Text(formatFontScale(_hebrewScale)),
          contentPadding: const EdgeInsets.only(left: 32, right: 16),
          onTap: () {
            _editFontScale(
              currentValue: _hebrewScale,
              surface: _FontSurface.hebrew,
              onSave: _setHebrewScale,
            );
          },
        ),
        ListTile(
          title: Text(l10n.greekTextSize),
          trailing: Text(formatFontScale(_greekScale)),
          contentPadding: const EdgeInsets.only(left: 32, right: 16),
          onTap: () {
            _editFontScale(
              currentValue: _greekScale,
              surface: _FontSurface.greek,
              onSave: _setGreekScale,
            );
          },
        ),
        ListTile(
          title: Text(l10n.secondPanelTextSize),
          trailing: Text(formatFontScale(_bibleScale)),
          contentPadding: const EdgeInsets.only(left: 32, right: 16),
          onTap: () {
            _editFontScale(
              currentValue: _bibleScale,
              surface: _FontSurface.bible,
              onSave: _setBibleScale,
            );
          },
        ),
        ListTile(
          title: Text(l10n.lexiconTextSize),
          trailing: Text(formatFontScale(_lexiconScale)),
          contentPadding: const EdgeInsets.only(left: 32, right: 16),
          onTap: () {
            _editFontScale(
              currentValue: _lexiconScale,
              surface: _FontSurface.lexicon,
              onSave: _setLexiconScale,
            );
          },
        ),
      ],
    );
  }
}
