import 'package:gbt/common/reference.dart';
import 'package:gbt/design/components/bottom_sheet_header.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/elements/TextInput.dart';
import 'package:gbt/design/input_style.dart';
import 'package:gbt/design/spacing.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/book_names.dart';
import 'package:gbt/reader/reference_parser.dart';
import 'package:gbt/reader/reference_picker_view_model.dart';
import 'package:material_ui/material_ui.dart';

class ReferencePickerSheet extends StatefulWidget {
  const ReferencePickerSheet({
    super.key,
    required this.currentReference,
    this.onSubmitted,
  });

  final Reference currentReference;
  final ValueChanged<Reference>? onSubmitted;

  static Future<Reference?> show(
    BuildContext context, {
    required Reference currentReference,
  }) {
    return ModalBottomSheet.show<Reference>(
      context,
      builder: (sheetContext) =>
          ReferencePickerSheet(currentReference: currentReference),
    );
  }

  @override
  State<ReferencePickerSheet> createState() => _ReferencePickerSheetState();
}

class _ReferencePickerSheetState extends State<ReferencePickerSheet> {
  final _controller = TextEditingController();
  late ReferencePickerViewModel _viewModel;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final l10n = AppLocalizations.of(context)!;
    final books = [
      for (var id = 1; id <= 66; id++)
        ReferenceBook(id: id, name: bookNameFromLocalizations(l10n, id)),
    ];
    _viewModel = ReferencePickerViewModel(
      currentReference: widget.currentReference,
      books: books,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  void _syncController() {
    final text = _viewModel.reference;
    if (_controller.text == text) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _handleTextChanged(String value) {
    _viewModel.setReference(value);
  }

  void _handleSubmitted() {
    if (_viewModel.canSubmit) {
      _submit();
      return;
    }
    if (_viewModel.selectTopMatch()) {
      _syncController();
    }
  }

  void _selectBook(int bookId) {
    _viewModel.selectBook(bookId);
    _syncController();
  }

  void _selectChapter(int chapter) {
    _viewModel.selectChapter(chapter);
    _syncController();
  }

  void _selectVerse(int verse) {
    _viewModel.selectVerse(verse);
    _syncController();
  }

  void _goBack() {
    _viewModel.goBack();
    _syncController();
  }

  void _submit() {
    final target = _viewModel.target;
    if (target == null) return;
    widget.onSubmitted?.call(target);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(target);
    }
  }

  void _cancel() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final placeholder =
            '${bookNameFromLocalizations(l10n, widget.currentReference.bookId)} '
            '${widget.currentReference.chapter}:'
            '${widget.currentReference.verse}';

        return Column(
          children: [
            BottomSheetHeader(
              title: Text(l10n.referencePickerTitle),
              actions: [
                Button.icon(
                  icon: Icons.close,
                  text: l10n.close,
                  onPressed: _cancel,
                ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(Spacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildReferenceInput(context, l10n, placeholder),
                    if (_viewModel.invalid) ...[
                      const SizedBox(height: Spacing.xs),
                      Text(
                        l10n.referencePickerInvalid,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ],
                    if (_viewModel.stage != ReferencePickerStage.books) ...[
                      const SizedBox(height: Spacing.xs),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Button.ghost(
                          key: const ValueKey('referencePickerBack'),
                          icon: Icons.arrow_back,
                          text: _backLabel(l10n),
                          isCompact: true,
                          onPressed: _goBack,
                        ),
                      ),
                    ],
                    const SizedBox(height: Spacing.sm),
                    Expanded(child: _buildBody(context)),
                    const SizedBox(height: Spacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: Spacing.sm,
                      children: [
                        Button.outlined(text: l10n.cancel, onPressed: _cancel),
                        Button.filled(
                          text: l10n.go,
                          onPressed: _viewModel.canSubmit ? _submit : null,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  String _backLabel(AppLocalizations l10n) {
    final book = _viewModel.book;
    final isSingleChapter = book != null && _viewModel.chapterCount == 1;
    if (_viewModel.stage == ReferencePickerStage.verses && !isSingleChapter) {
      return l10n.referencePickerBackToChapters;
    }
    return l10n.referencePickerBackToBooks;
  }

  Widget _buildReferenceInput(
    BuildContext context,
    AppLocalizations l10n,
    String placeholder,
  ) {
    final theme = Theme.of(context);
    final padding =
        (InputStyle.heightOf(context) - InputStyle.lineHeightOf(context)) / 2;
    const outlineGap = 4.0;

    return Stack(
      alignment: AlignmentDirectional.centerStart,
      children: [
        if (_viewModel.reference.isEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: padding - outlineGap,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      placeholder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: InputStyle.textStyle(
                        context,
                      ).copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                ),
              ),
            ),
          ),
        Semantics(
          label: l10n.referencePickerReferenceLabel,
          child: TextInput(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.go,
            onChanged: _handleTextChanged,
            onSubmitted: (_) => _handleSubmitted(),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    return switch (_viewModel.stage) {
      ReferencePickerStage.books => _buildBookList(context),
      ReferencePickerStage.chapters => _buildChapterGrid(context),
      ReferencePickerStage.verses => _buildVerseGrid(context),
    };
  }

  Widget _buildBookList(BuildContext context) {
    final books = _viewModel.books;
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: books.length,
      itemBuilder: (context, index) {
        final book = books[index];
        return ListTile(
          key: ValueKey('referencePickerBook-${book.id}'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(book.name),
          onTap: () => _selectBook(book.id),
        );
      },
    );
  }

  Widget _buildChapterGrid(BuildContext context) {
    final selectedChapter = _viewModel.highlightedChapter;
    return GridView.builder(
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 64,
        mainAxisSpacing: Spacing.sm,
        crossAxisSpacing: Spacing.sm,
        childAspectRatio: 1.5,
      ),
      itemCount: _viewModel.chapterCount,
      itemBuilder: (context, index) {
        final chapter = index + 1;
        void onPressed() => _selectChapter(chapter);
        final key = ValueKey('referencePickerChapter-$chapter');
        if (chapter == selectedChapter) {
          return Button.filled(
            key: key,
            text: '$chapter',
            isExpanded: true,
            isCompact: true,
            onPressed: onPressed,
          );
        }
        return Button.outlined(
          key: key,
          text: '$chapter',
          isExpanded: true,
          isCompact: true,
          onPressed: onPressed,
        );
      },
    );
  }

  Widget _buildVerseGrid(BuildContext context) {
    final selectedVerse = _viewModel.highlightedVerse;
    return GridView.builder(
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 64,
        mainAxisSpacing: Spacing.sm,
        crossAxisSpacing: Spacing.sm,
        childAspectRatio: 1.5,
      ),
      itemCount: _viewModel.verseCount,
      itemBuilder: (context, index) {
        final verse = index + 1;
        void onPressed() => _selectVerse(verse);
        final key = ValueKey('referencePickerVerse-$verse');
        if (verse == selectedVerse) {
          return Button.filled(
            key: key,
            text: '$verse',
            isExpanded: true,
            isCompact: true,
            onPressed: onPressed,
          );
        }
        return Button.outlined(
          key: key,
          text: '$verse',
          isExpanded: true,
          isCompact: true,
          onPressed: onPressed,
        );
      },
    );
  }
}
