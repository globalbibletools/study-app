import 'package:gbt/design/components/bottom_sheet_header.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/features/search/similar_verses_view_model.dart';
import 'package:material_ui/material_ui.dart';

class ParallelTranslationsSheet extends StatelessWidget {
  const ParallelTranslationsSheet({super.key, required this.viewModel});

  final SimilarVersesViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, child) {
        final l10n = AppLocalizations.of(context)!;
        final bibleTheme = context.scriptureTypography.bible;
        final resources = viewModel.availableBibles;

        return Column(
          children: [
            BottomSheetHeader(
              title: Text(l10n.parallelTranslations),
              actions: [
                Button.icon(
                  icon: Icons.close,
                  text: l10n.close,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const Divider(height: 1),
            Expanded(
              child: resources.isEmpty
                  ? Center(
                      child: Text(
                        l10n.bibleTranslation,
                        style: bibleTheme.bodyMedium,
                      ),
                    )
                  : ListView.builder(
                      itemCount: resources.length,
                      itemBuilder: (context, index) {
                        final resource = resources[index];
                        final isSelected = viewModel.isBibleSelected(
                          resource.id,
                        );
                        final isInstalled =
                            resource.installableDetails?.installState ==
                            InstallState.installed;

                        return CheckboxListTile(
                          value: isSelected,
                          onChanged: (_) => viewModel.toggleBible(resource),
                          title: Text(
                            resource.resourceName.isNotEmpty
                                ? resource.resourceName
                                : resource.id,
                            style: bibleTheme.bodyLarge,
                          ),
                          subtitle:
                              resource.creatorName != null &&
                                  resource.creatorName!.isNotEmpty
                              ? Text(
                                  resource.creatorName!,
                                  style: bibleTheme.bodyMedium,
                                )
                              : null,
                          secondary: !isInstalled
                              ? Button.icon(
                                  icon: Icons.download,
                                  text: l10n.download,
                                  onPressed: () =>
                                      viewModel.toggleBible(resource),
                                )
                              : null,
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
