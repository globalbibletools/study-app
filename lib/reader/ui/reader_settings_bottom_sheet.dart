import 'package:gbt/design/components/bottom_sheet_header.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/design/spacing.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reader/ui/section_bible.dart';
import 'package:gbt/reader/ui/section_font_size.dart';
import 'package:gbt/reader/ui/section_gloss_language.dart';
import 'package:gbt/reader/ui/section_verse_layout.dart';
import 'package:material_ui/material_ui.dart';

class ReaderSettingsBottomSheet extends StatelessWidget {
  const ReaderSettingsBottomSheet({super.key});

  static Future<void> show(BuildContext context) async {
    await ModalBottomSheet.show<void>(
      context,
      builder: (sheetContext) => const ReaderSettingsBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Column(
      children: [
        BottomSheetHeader(title: Text(l10n.readerSettings)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: Spacing.md),
            children: const [
              GlossLanguageSection(),
              BibleSection(),
              VerseLayoutSection(),
              FontSizeSection(),
            ],
          ),
        ),
      ],
    );
  }
}
