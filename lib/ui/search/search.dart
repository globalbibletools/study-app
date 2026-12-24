import 'package:database_builder/database_builder.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/common/book_name.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/elements/TextInput.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/ui/search/keyboard.dart';

import 'search_manager.dart';

class _SearchVerseItem extends StatelessWidget {
  const _SearchVerseItem({
    super.key,
    required this.verseContentFuture,
    required this.formattedReference,
    required this.textDirection,
  });

  final Future<TextSpan> verseContentFuture;
  final String formattedReference;
  final TextDirection textDirection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final title = Text(
      formattedReference,
      style: textTheme.titleSmall!.copyWith(
        color: textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
      ),
    );

    return FutureBuilder<TextSpan>(
      future: verseContentFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          final l10n = AppLocalizations.of(context)!;
          return ListTile(
            title: title,
            subtitle: Text(l10n.errorLoadingVerse(snapshot.error.toString())),
          );
        }
        if (snapshot.connectionState == ConnectionState.done) {
          return ListTile(
            title: title,
            subtitle: Text.rich(
              snapshot.data!,
              textDirection: textDirection,
              style: context.scriptureTypography.hebrewGreek.headlineSmall!
                  .copyWith(fontSize: 20.0),
            ),
          );
        }
        return const SizedBox(height: 75);
      },
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final manager = SearchPageManager();
  late final TextEditingController _controller;
  TextDirection _textDirection = TextDirection.rtl;
  final _focusNode = FocusNode();
  bool _useSystemKeyboard = false;
  bool _isSwitchingKeyboard = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChange);
    _textDirection = manager.savedTextDirection();
    _useSystemKeyboard = manager.shouldUseSystemKeyboard();
  }

  void _onTextChanged() {
    manager.searchWordPrefixAtCursor(_controller.value);
  }

  void _onFocusChange() {
    setState(() {});
  }

  Future<void> _toggleKeyboardType() async {
    // Switching FROM system keyboard TO in-app keyboard
    if (_useSystemKeyboard) {
      setState(() {
        // Step 1: Start the transition.
        // The _isSwitchingKeyboard flag prevents the in-app keyboard from appearing immediately.
        _isSwitchingKeyboard = true;
        _useSystemKeyboard = false;
      });

      // Wait for the system keyboard's dismiss animation to finish.
      await Future.delayed(const Duration(milliseconds: 200));
      if (!mounted) return;

      setState(() {
        // Step 2: End the transition.
        // The system keyboard is now gone, so show the in-app keyboard.
        _isSwitchingKeyboard = false;
      });
    } else {
      // Switching FROM in-app keyboard TO system keyboard is simple.
      // The in-app keyboard will disappear instantly, and the
      // system keyboard will be triggered by the TextField becoming editable.
      setState(() {
        _useSystemKeyboard = true;
      });
    }
  }

  void _updateControllerWithoutTriggeringSearch(String word) {
    _controller.removeListener(_onTextChanged);
    manager.clearCandidateList();
    _controller.value = manager.replaceWordAtCursor(_controller.value, word);
    _controller.addListener(_onTextChanged);
  }

  void _clearScreen() {
    _controller.clear();
    manager.searchWordPrefixAtCursor(_controller.value);
    manager.clearCandidateList();
    manager.clearVerseResults();
  }

  void _submitSearch() {
    manager.clearCandidateList();
    manager.searchVerses(_controller.text);
    _focusNode.unfocus();
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = _textDirection == TextDirection.rtl;
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.search),
        actions: [
          Button.icon(
            icon: _useSystemKeyboard
                ? Icons.keyboard_hide_outlined
                : Icons.keyboard_alt_outlined,
            onPressed: () {
              _toggleKeyboardType();
              manager.setUseSystemKeyboard(_useSystemKeyboard);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Directionality(
          textDirection: _textDirection,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.only(
                  left: isRtl ? 8 : 16,
                  top: 8,
                  right: isRtl ? 16 : 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Theme(
                        data: Theme.of(context).copyWith(
                          textTheme: context.scriptureTypography.hebrewGreek,
                        ),
                        child: TextInput(
                          controller: _controller,
                          focusNode: _focusNode,
                          autofocus: true,
                          keyboardType: _useSystemKeyboard
                              ? null
                              : TextInputType.none,
                          textInputAction: TextInputAction.search,
                          leadingIcon: Icons.search,
                          onSubmitted: manager.searchVerses,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Button.filled(
                      text: AppLocalizations.of(context)!.search,
                      onPressed: _submitSearch,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ValueListenableBuilder<VerseSearchResults?>(
                  valueListenable: manager.verseResultsNotifier,
                  builder: (context, results, child) {
                    if (results == null) {
                      return const SizedBox();
                    }

                    // if (results.length == 0) {
                    //   return Padding(
                    //     padding: const EdgeInsets.all(16.0),
                    //     child: Text(
                    //       AppLocalizations.of(context)!.resultsCount(0),
                    //       style: TextStyle(
                    //         color: Theme.of(context).disabledColor,
                    //       ),
                    //     ),
                    //   );
                    // }

                    return Directionality(
                      textDirection: _textDirection,
                      child: ListView.builder(
                        itemCount: results.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 16.0),
                                child: Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.resultsCount(results.length),
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium!
                                        .color
                                        ?.withValues(alpha: 0.7),
                                    fontSize: 20,
                                  ),
                                  // TODO: We will need to handle the app language directionality
                                  // when we support RTL languages like Arabic. This ensures the
                                  // number is on the correct side: 57 results vs results 57.
                                  textDirection: TextDirection.ltr,
                                ),
                              ),
                            );
                          }
                          final reference = results.references[index - 1];
                          final formattedReference = _formatReference(
                            reference,
                          );
                          return _SearchVerseItem(
                            key: ValueKey(reference),
                            verseContentFuture: manager.getVerseContent(
                              results.searchWords,
                              reference,
                              Theme.of(context).colorScheme.primary,
                              20.0,
                            ),
                            formattedReference: formattedReference,
                            textDirection: _textDirection,
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
              if (_focusNode.hasFocus &&
                  !_useSystemKeyboard &&
                  !_isSwitchingKeyboard)
                HebrewGreekKeyboard(
                  controller: _controller,
                  backgroundColor: Color.lerp(
                    Theme.of(context).scaffoldBackgroundColor,
                    Theme.of(context).colorScheme.surface,
                    0.5,
                  )!,
                  keyColor: Theme.of(context).colorScheme.surface,
                  keyTextColor: Theme.of(context).colorScheme.onSurface,
                  onLanguageChange: (textDirection) {
                    setState(() {
                      _textDirection = textDirection;
                      manager.saveDirection(textDirection);
                      _clearScreen();
                    });
                  },
                  fixFinalForms: fixFinalForms,
                  isHebrew: _textDirection == TextDirection.rtl,
                  candidatesNotifier: manager.candidatesNotifier,
                  onCandidateTapped: (candidate) {
                    _updateControllerWithoutTriggeringSearch(candidate);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatReference(Reference reference) {
    final bookName = bookNameForId(context, reference.bookId);
    return '$bookName ${reference.chapter}:${reference.verse}';
  }
}
