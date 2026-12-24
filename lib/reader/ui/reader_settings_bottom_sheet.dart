import 'package:gbt/design/components/bottom_sheet_header.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/design/spacing.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/ui/section_bible.dart';
import 'package:gbt/reader/ui/section_font_size.dart';
import 'package:gbt/reader/ui/section_gloss_language.dart';
import 'package:gbt/reader/ui/section_parallel_bible.dart';
import 'package:gbt/reader/ui/section_verse_layout.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:material_ui/material_ui.dart';

class ReaderSettingsBottomSheet extends StatelessWidget {
  const ReaderSettingsBottomSheet({super.key, this.viewModel});

  final ReaderSettingsViewModel? viewModel;

  static Future<void> show(BuildContext context) async {
    final viewModel = getIt<ReaderSettingsViewModel>();
    await viewModel.refreshResources();
    if (!context.mounted) return;
    await ModalBottomSheet.show<void>(
      context,
      builder: (sheetContext) =>
          ReaderSettingsBottomSheet(viewModel: viewModel),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = viewModel ?? getIt<ReaderSettingsViewModel>();
    final l10n = AppLocalizations.of(context)!;

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        return Column(
          children: [
            BottomSheetHeader(title: Text(l10n.readerSettings)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: Spacing.md),
                children: [
                  GlossLanguageSection(
                    currentLanguageName:
                        settings.currentGlossLanguageName ?? l10n.notSet,
                    glossResources: settings.glossResources,
                    onSelected: settings.selectGlossLang,
                  ),
                  BibleSection(
                    currentBibleName: settings.currentBibleName ?? l10n.notSet,
                    bibleResources: settings.bibleResources,
                    onSelected: settings.selectBible,
                  ),
                  ParallelBibleSection(
                    enabled: settings.parallelBibleEnabled.value,
                    onChanged: settings.setParallelBibleEnabled,
                  ),
                  VerseLayoutSection(
                    verseLayout: settings.verseLayout.value,
                    onChanged: settings.setVerseLayout,
                  ),
                  FontSizeSection(
                    hebrewScale: settings.hebrewFontScale.value,
                    greekScale: settings.greekFontScale.value,
                    bibleScale: settings.bibleFontScale.value,
                    lexiconScale: settings.lexiconFontScale.value,
                    onHebrewScaleChanged: settings.setHebrewFontScale,
                    onGreekScaleChanged: settings.setGreekFontScale,
                    onBibleScaleChanged: settings.setBibleFontScale,
                    onLexiconScaleChanged: settings.setLexiconFontScale,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
