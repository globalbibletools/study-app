import 'package:flutter/foundation.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/design/spacing.dart';
import 'package:gbt/design/typography.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:material_ui/material_ui.dart';

enum FontSurface { hebrew, greek, bible, lexicon }

String formatFontScale(double scale) => '${scale.toStringAsFixed(1)}x';

typedef FontScaleChanged = Future<void> Function(double scale);

class FontSizeSection extends StatefulWidget {
  const FontSizeSection({super.key});

  @override
  State<FontSizeSection> createState() => _FontSizeSectionState();
}

class _FontSizeSectionState extends State<FontSizeSection> {
  final _settings = getIt<SettingsRepository>();

  String _previewWord(AppLocalizations l10n, FontSurface surface) {
    return switch (surface) {
      FontSurface.hebrew => 'דָּבָר',
      FontSurface.greek => 'λόγος',
      FontSurface.bible || FontSurface.lexicon => l10n.textSizePreviewWord,
    };
  }

  TextStyle _previewStyle(
    BuildContext context,
    FontSurface surface,
    double scale,
  ) {
    final theme = Theme.of(context);
    final scripture =
        theme.extension<ScriptureTypography>() ?? ScriptureTypography.light;
    return switch (surface) {
      FontSurface.hebrew || FontSurface.greek => TypeScale.atSize(
        scripture.hebrewGreek.headlineSmall!,
        20 * scale,
      ),
      FontSurface.bible => TypeScale.atSize(
        scripture.bible.headlineSmall!,
        20 * scale,
      ),
      FontSurface.lexicon => TypeScale.atSize(
        theme.textTheme.bodyMedium!,
        14 * scale,
      ),
    };
  }

  Future<void> _editFontScale(
    BuildContext context, {
    required double currentValue,
    required FontSurface surface,
    required FontScaleChanged onSave,
  }) async {
    final value = await _showFontScaleDialog(
      context,
      currentValue: currentValue,
      surface: surface,
    );
    if (value == null) return;
    if ((value - currentValue).abs() < 0.000001) return;
    await onSave(value);
  }

  Future<double?> _showFontScaleDialog(
    BuildContext context, {
    required double currentValue,
    required FontSurface surface,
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
                    Text(
                      _previewWord(l10n, surface),
                      style: _previewStyle(context, surface, value),
                    ),
                    const Spacer(),
                    Slider(
                      value: value,
                      min: SettingsRepository.minFontScale,
                      max: SettingsRepository.maxFontScale,
                      divisions: SettingsRepository.fontScaleDivisions,
                      label: formatFontScale(value),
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

  Widget _scaleTile(
    BuildContext context, {
    required String title,
    required ValueListenable<double> scaleListenable,
    required FontSurface surface,
    required FontScaleChanged onSave,
  }) {
    return ValueListenableBuilder<double>(
      valueListenable: scaleListenable,
      builder: (context, scale, _) {
        return ListTile(
          title: Text(title),
          trailing: Text(formatFontScale(scale)),
          contentPadding: const EdgeInsets.only(
            left: Spacing.xl,
            right: Spacing.md,
          ),
          onTap: () {
            _editFontScale(
              context,
              currentValue: scale,
              surface: surface,
              onSave: onSave,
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
        _scaleTile(
          context,
          title: l10n.hebrewTextSize,
          scaleListenable: _settings.hebrewFontScale,
          surface: FontSurface.hebrew,
          onSave: _settings.hebrewFontScale.set,
        ),
        _scaleTile(
          context,
          title: l10n.greekTextSize,
          scaleListenable: _settings.greekFontScale,
          surface: FontSurface.greek,
          onSave: _settings.greekFontScale.set,
        ),
        _scaleTile(
          context,
          title: l10n.secondPanelTextSize,
          scaleListenable: _settings.bibleFontScale,
          surface: FontSurface.bible,
          onSave: _settings.bibleFontScale.set,
        ),
        _scaleTile(
          context,
          title: l10n.lexiconTextSize,
          scaleListenable: _settings.wordDetailsFontScale,
          surface: FontSurface.lexicon,
          onSave: _settings.wordDetailsFontScale.set,
        ),
      ],
    );
  }
}
