import 'dart:async';

import 'package:gbt/common/book_name.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/design/spacing.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reader/ui/reader_view.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/common/verse_list_item.dart';
import 'package:gbt/ui/common/word_popup.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:gbt/word_details/similar_verses_view_model.dart';
import 'package:gbt/word_details/ui/parallel_translations_sheet.dart';
import 'package:material_ui/material_ui.dart';

export 'package:gbt/word_details/similar_verses_view_model.dart'
    show SearchType;

class SimilarVersesPage extends StatefulWidget {
  const SimilarVersesPage({super.key, required this.viewModel});

  final SimilarVersesViewModel viewModel;

  static Future<void> navigateTo(
    BuildContext context,
    String word,
    String strongsCode,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final messengerViewModel = getIt<MessengerViewModel>();
    SimilarVersesViewModel viewModel;
    try {
      viewModel = await SimilarVersesViewModel.create(word, strongsCode);
    } catch (error, stackTrace) {
      log.error(
        'Failed to load similar verses for $word',
        error: error,
        stackTrace: stackTrace,
      );
      messengerViewModel.showError(l10n.errorLoadingContent);
      return;
    }

    if (!context.mounted) {
      viewModel.dispose();
      return;
    }

    try {
      await Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => SimilarVersesPage(viewModel: viewModel),
        ),
      );
    } catch (_) {
      viewModel.dispose();
      rethrow;
    }
  }

  @override
  State<SimilarVersesPage> createState() => _SimilarVersesPageState();
}

class _SimilarVersesPageState extends State<SimilarVersesPage> {
  late final SimilarVersesViewModel viewModel;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    viewModel = widget.viewModel;
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    WordPopup.dismissActive();
    _scrollController.dispose();
    viewModel.dispose();
    super.dispose();
  }

  void _openPreview(Reference reference) {
    WordPopup.dismissActive();
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (context) => ReaderView.preview(reference: reference),
      ),
    );
  }

  Future<void> _openParallelTranslations() {
    return ModalBottomSheet.show<void>(
      context,
      builder: (sheetContext) =>
          ParallelTranslationsSheet(viewModel: viewModel),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, child) {
        final l10n = AppLocalizations.of(context)!;
        final theme = Theme.of(context);
        final textDirection = viewModel.isRtl
            ? TextDirection.rtl
            : TextDirection.ltr;
        final root = viewModel.root;
        final verseList = viewModel.similarVerses;

        return Scaffold(
          appBar: AppBar(
            centerTitle: false,
            title: root == null
                ? const SizedBox()
                : Text(
                    root,
                    style: context.scriptureTypography.hebrewGreek.titleLarge,
                  ),
            actions: [
              Button.icon(
                icon: Icons.table_rows_outlined,
                text: l10n.parallelTranslations,
                onPressed: _openParallelTranslations,
              ),
            ],
          ),
          body: Directionality(
            textDirection: textDirection,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Spacing.sm),
                  child: SegmentedButton<SearchType>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment<SearchType>(
                        value: SearchType.root,
                        label: Text(l10n.root),
                      ),
                      ButtonSegment<SearchType>(
                        value: SearchType.exact,
                        label: Text(l10n.exact),
                      ),
                    ],
                    selected: {viewModel.searchType},
                    onSelectionChanged: (selection) {
                      unawaited(viewModel.search(selection.first));
                    },
                  ),
                ),
                Expanded(
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (notification is ScrollStartNotification ||
                          notification is ScrollUpdateNotification) {
                        WordPopup.dismissActive();
                      }
                      return false;
                    },
                    child: ListView.builder(
                      controller: _scrollController,
                      itemCount: verseList.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return Center(
                            child: Text(
                              l10n.resultsCount(verseList.length),
                              style: theme.textTheme.headlineSmall,
                              // TODO: Support app language text direction after adding Arabic
                              textDirection: TextDirection.ltr,
                            ),
                          );
                        }
                        final referenceIndex = index - 1;
                        final reference = verseList[referenceIndex];
                        final formattedReference = _formatReference(reference);
                        return VerseListItem(
                          key: ValueKey(reference),
                          wordsFuture: viewModel.getVerseWords(reference),
                          highlightPredicate: viewModel.isWordHighlighted,
                          formattedReference: formattedReference,
                          textDirection: textDirection,
                          onReferenceTapped: () => _openPreview(reference),
                          parallelVerses: viewModel.getParallelVersesFor(
                            reference,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatReference(Reference reference) {
    final bookName = bookNameForId(context, reference.bookId);
    return '$bookName ${reference.chapter}:${reference.verse}';
  }
}
