import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/common/book_name.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/ui/reader_view.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/ui/common/verse_list_item.dart';
import 'package:gbt/ui/common/word_popup.dart';
import 'package:gbt/ui/home/word_details_dialog/similar_verses/parallel_translations_sheet.dart';

import 'similar_verse_manager.dart';

enum SearchType { root, exact }

class SimilarVersesPage extends StatefulWidget {
  const SimilarVersesPage({
    super.key,
    required this.word,
    required this.strongsCode,
  });

  final String word;
  final String strongsCode;

  @override
  State<SimilarVersesPage> createState() => _SimilarVersesPageState();
}

class _SimilarVersesPageState extends State<SimilarVersesPage> {
  final manager = SimilarVerseManager();
  late final ScrollController _scrollController;
  SearchType _searchType = SearchType.root;

  TextDirection get _textDirection => widget.strongsCode.startsWith('H')
      ? TextDirection.rtl
      : TextDirection.ltr;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    manager.init(widget.word, widget.strongsCode);
  }

  @override
  void dispose() {
    WordPopup.dismissActive();
    _scrollController.dispose();
    manager.dispose();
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      children: [
        AppBar(
          primary: false,
          title: ValueListenableBuilder(
            valueListenable: manager.rootNotifier,
            builder: (context, root, child) {
              if (root == null) return const SizedBox();
              return Text(
                root,
                style: context.scriptureTypography.hebrewGreek.titleLarge,
              );
            },
          ),
          actions: [
            Button.icon(
              icon: Icons.table_rows_outlined,
              text: l10n.parallelTranslations,
              onPressed: () => showParallelTranslationsSheet(
                context,
                onChanged: () => manager.reloadParallelVerses(),
              ),
            ),
          ],
        ),
        Expanded(
          child: Directionality(
            textDirection: _textDirection,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: CupertinoSegmentedControl<SearchType>(
                    children: {
                      SearchType.root: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20.0),
                        child: Text(l10n.root),
                      ),
                      SearchType.exact: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20.0),
                        child: Text(l10n.exact),
                      ),
                    },
                    onValueChanged: (SearchType value) {
                      setState(() {
                        _searchType = value;
                      });
                      manager.search(widget.word, widget.strongsCode, value);
                    },
                    groupValue: _searchType,
                  ),
                ),
                Expanded(
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      manager.similarVersesNotifier,
                      manager.parallelVersesRevisionNotifier,
                    ]),
                    builder: (context, child) {
                      final verseList = manager.similarVersesNotifier.value;

                      return NotificationListener<ScrollNotification>(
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
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyLarge
                                        ?.color
                                        ?.withAlpha(178),
                                    fontSize: 20,
                                  ),
                                  // TODO: Support app language text direction after adding Arabic
                                  textDirection: TextDirection.ltr,
                                ),
                              );
                            }
                            final referenceIndex = index - 1;
                            final reference = verseList[referenceIndex];
                            final formattedReference = _formatReference(
                              reference,
                            );
                            return VerseListItem(
                              key: ValueKey(reference),
                              wordsFuture: manager.getVerseWords(reference),
                              highlightPredicate: (word) =>
                                  manager.isWordHighlighted(
                                    word,
                                    widget.word,
                                    widget.strongsCode,
                                    _searchType,
                                  ),
                              formattedReference: formattedReference,
                              textDirection: _textDirection,
                              onReferenceTapped: () => _openPreview(reference),
                              parallelVerses: manager.getParallelVersesFor(
                                reference,
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _formatReference(Reference reference) {
    final bookName = bookNameForId(context, reference.bookId);
    return '$bookName ${reference.chapter}:${reference.verse}';
  }
}
