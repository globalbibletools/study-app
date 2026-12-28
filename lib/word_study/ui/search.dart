import 'dart:async';

import 'package:database_builder/database_builder.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/elements/TextInput.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/word_study/search_view_model.dart';
import 'package:gbt/word_study/ui/verse_results_list.dart';
import 'package:gbt/word_study/ui/keyboard.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final SearchViewModel _viewModel;
  TextDirection _textDirection = TextDirection.rtl;
  bool _useSystemKeyboard = false;
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    _viewModel = SearchViewModel();
    _textDirection = _viewModel.savedTextDirection();
    _useSystemKeyboard = _viewModel.shouldUseSystemKeyboard();
  }

  void _toggleKeyboardType() {
    setState(() {
      _useSystemKeyboard = !_useSystemKeyboard;
    });
    _viewModel.setUseSystemKeyboard(_useSystemKeyboard);
  }

  void _onDirectionChanged(TextDirection direction) {
    _viewModel.saveDirection(direction);
    _viewModel.clearSearch();
    _searchText = '';
    setState(() {
      _textDirection = direction;
    });
  }

  void _submitSearch() {
    _viewModel.submitSearch(_searchText);
    FocusScope.of(context).unfocus();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = _textDirection == TextDirection.rtl;
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, child) {
        final state = _viewModel.state;
        return Scaffold(
          appBar: AppBar(
            title: Text(AppLocalizations.of(context)!.search),
            actions: [
              Button.icon(
                icon: _useSystemKeyboard
                    ? Icons.keyboard_hide_outlined
                    : Icons.keyboard_alt_outlined,
                onPressed: _toggleKeyboardType,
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
                              textTheme:
                                  context.scriptureTypography.hebrewGreek,
                            ),
                            child: TextInput(
                              autofocus: true,
                              textInputAction: TextInputAction.search,
                              leadingIcon: Icons.search,
                              onChanged: (value) => _searchText = value,
                              onSubmitted: (value) {
                                _searchText = value;
                                _submitSearch();
                              },
                              keyboardBuilder: _useSystemKeyboard
                                  ? null
                                  : (context, controller) => _SearchKeyboard(
                                      controller: controller,
                                      viewModel: _viewModel,
                                      isHebrew:
                                          _textDirection == TextDirection.rtl,
                                      onLanguageChange: _onDirectionChanged,
                                      onTextChanged: (value) =>
                                          _searchText = value,
                                    ),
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
                    child: switch (state) {
                      SearchIdle() => const SizedBox(),
                      SearchSearching() => const Center(
                        child: CircularProgressIndicator(),
                      ),
                      final VerseSearchResults results => VerseResultsList(
                        key: ValueKey(results.searchPhrase),
                        loader: results.loader,
                        totalCount: results.count,
                        textDirection: _textDirection,
                        glossTextDirection: _viewModel.glossTextDirection,
                        glossLangCode: _viewModel.glossLangCode,
                      ),
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SearchKeyboard extends StatefulWidget {
  const _SearchKeyboard({
    required this.controller,
    required this.viewModel,
    required this.isHebrew,
    required this.onLanguageChange,
    required this.onTextChanged,
  });

  final TextEditingController controller;
  final SearchViewModel viewModel;
  final bool isHebrew;
  final ValueChanged<TextDirection> onLanguageChange;
  final ValueChanged<String> onTextChanged;

  @override
  State<_SearchKeyboard> createState() => _SearchKeyboardState();
}

class _SearchKeyboardState extends State<_SearchKeyboard> {
  bool _applyingEdit = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    unawaited(widget.viewModel.updateCandidates(widget.controller.value));
  }

  @override
  void didUpdateWidget(covariant _SearchKeyboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      unawaited(widget.viewModel.updateCandidates(widget.controller.value));
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    widget.onTextChanged(widget.controller.text);
    if (_applyingEdit) return;
    unawaited(widget.viewModel.updateCandidates(widget.controller.value));
  }

  void _selectCandidate(String candidate) {
    widget.viewModel.clearCandidateList();
    _applyingEdit = true;
    try {
      widget.controller.value = widget.viewModel.replaceWordAtCursor(
        widget.controller.value,
        candidate,
      );
    } finally {
      _applyingEdit = false;
    }
  }

  void _onLanguageChange(TextDirection direction) {
    widget.controller.clear();
    widget.onLanguageChange(direction);
  }

  @override
  Widget build(BuildContext context) {
    return HebrewGreekKeyboard(
      controller: widget.controller,
      backgroundColor: Color.lerp(
        Theme.of(context).scaffoldBackgroundColor,
        Theme.of(context).colorScheme.surface,
        0.5,
      )!,
      keyColor: Theme.of(context).colorScheme.surface,
      keyTextColor: Theme.of(context).colorScheme.onSurface,
      onLanguageChange: _onLanguageChange,
      fixFinalForms: fixFinalForms,
      isHebrew: widget.isHebrew,
      candidates: widget.viewModel.candidates,
      onCandidateTapped: _selectCandidate,
    );
  }
}
