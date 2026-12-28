import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:gbt/domains/original_text/bible_navigation.dart';
import 'package:gbt/l10n/book_names.dart';
import 'package:gbt/services/service_locator.dart';

import 'book_selector.dart';
import 'number_selector.dart';
import 'numeric_keypad.dart';

enum ReferenceInputMode { none, book, chapter, verse }

class ReferenceChooser extends StatefulWidget {
  final String currentBookName;
  final int currentBookId;
  final int currentChapter;
  final int currentVerse;
  final Function(int bookId, int chapter) onChapterSelected;
  final Function(int verse) onVerseSelected;

  const ReferenceChooser({
    super.key,
    required this.currentBookName,
    required this.currentBookId,
    required this.currentChapter,
    required this.currentVerse,
    required this.onChapterSelected,
    required this.onVerseSelected,
  });

  @override
  State<ReferenceChooser> createState() => ReferenceChooserState();
}

class ReferenceChooserState extends State<ReferenceChooser> {
  final _bibleNavigation = getIt<BibleNavigation>();

  final _bookFocus = FocusNode();
  late FocusNode _chapterFocus;
  late FocusNode _verseFocus;

  final _chapterController = TextEditingController();
  final _verseController = TextEditingController();

  ReferenceInputMode _currentMode = ReferenceInputMode.none;
  Set<int> _enabledDigits = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9};
  int? _confirmedBookId;
  OverlayEntry? _keypadEntry;

  int get _chapterBookId => _confirmedBookId ?? widget.currentBookId;

  @override
  void initState() {
    super.initState();
    _chapterController.text = widget.currentChapter.toString();
    _verseController.text = widget.currentVerse.toString();

    _chapterFocus = FocusNode(onKeyEvent: _handlePhysicalKey);
    _verseFocus = FocusNode(onKeyEvent: _handlePhysicalKey);

    _chapterController.addListener(_updateAvailableDigits);
    _verseController.addListener(_updateAvailableDigits);

    _bookFocus.addListener(_onFocusChanged);
    _chapterFocus.addListener(_onFocusChanged);
    _verseFocus.addListener(_onFocusChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final entry = OverlayEntry(builder: _buildKeypad);
      _keypadEntry = entry;
      Overlay.of(context).insert(entry);
    });
  }

  /// Intercepts physical keyboard events (MacOS/Windows/iPad)
  KeyEventResult _handlePhysicalKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final key = event.logicalKey;

    // Handle Backspace
    if (key == LogicalKeyboardKey.backspace) {
      handleBackspace();
      return KeyEventResult.handled;
    }

    // Handle Enter
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      handleSubmit();
      return KeyEventResult.handled;
    }

    // Handle Digits (0-9 and Numpad 0-9)
    int? digit;
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
      digit = 0;
    } else if (key == LogicalKeyboardKey.digit1 ||
        key == LogicalKeyboardKey.numpad1) {
      digit = 1;
    } else if (key == LogicalKeyboardKey.digit2 ||
        key == LogicalKeyboardKey.numpad2) {
      digit = 2;
    } else if (key == LogicalKeyboardKey.digit3 ||
        key == LogicalKeyboardKey.numpad3) {
      digit = 3;
    } else if (key == LogicalKeyboardKey.digit4 ||
        key == LogicalKeyboardKey.numpad4) {
      digit = 4;
    } else if (key == LogicalKeyboardKey.digit5 ||
        key == LogicalKeyboardKey.numpad5) {
      digit = 5;
    } else if (key == LogicalKeyboardKey.digit6 ||
        key == LogicalKeyboardKey.numpad6) {
      digit = 6;
    } else if (key == LogicalKeyboardKey.digit7 ||
        key == LogicalKeyboardKey.numpad7) {
      digit = 7;
    } else if (key == LogicalKeyboardKey.digit8 ||
        key == LogicalKeyboardKey.numpad8) {
      digit = 8;
    } else if (key == LogicalKeyboardKey.digit9 ||
        key == LogicalKeyboardKey.numpad9) {
      digit = 9;
    }

    if (digit != null) {
      handleDigit(digit);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  void didUpdateWidget(covariant ReferenceChooser oldWidget) {
    super.didUpdateWidget(oldWidget);

    // 1. Update Chapter Controller only if value changed externally
    // AND we aren't currently editing it.
    final chapterStr = widget.currentChapter.toString();
    if (_chapterController.text != chapterStr &&
        _currentMode != ReferenceInputMode.chapter) {
      _chapterController.text = chapterStr;
    }

    // 2. Update Verse Controller only if value changed externally
    // AND we aren't currently editing it.
    final verseStr = widget.currentVerse.toString();
    if (_verseController.text != verseStr &&
        _currentMode != ReferenceInputMode.verse) {
      _verseController.text = verseStr;
    }

    // 3. If book or chapter changed, recalculate allowed digits for the virtual keyboard
    if (widget.currentBookId != oldWidget.currentBookId ||
        widget.currentChapter != oldWidget.currentChapter) {
      _updateAvailableDigits();
    }
  }

  void _activateMode(ReferenceInputMode mode) {
    if (_currentMode == mode) return;

    setState(() {
      _currentMode = mode;
      if (mode != ReferenceInputMode.chapter) {
        _confirmedBookId = null;
      }
    });

    if (mode == ReferenceInputMode.chapter) {
      _chapterController.clear();
      _chapterFocus.requestFocus();
    }
    if (mode == ReferenceInputMode.verse) {
      _verseController.clear();
      _verseFocus.requestFocus();
    }

    _rebuildKeypad();
    _updateAvailableDigits();
  }

  void _onFocusChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_currentMode == ReferenceInputMode.none) return;
      if (_bookFocus.hasFocus ||
          _chapterFocus.hasFocus ||
          _verseFocus.hasFocus) {
        return;
      }
      _resetAllInternal();
    });
  }

  void _resetAllInternal() {
    if (!mounted) return;
    setState(() {
      _currentMode = ReferenceInputMode.none;
      _confirmedBookId = null;
      _enabledDigits = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9};
    });
    _rebuildKeypad();
  }

  void _updateAvailableDigits() {
    if (!mounted) return;

    final Set<int> allowed;

    if (_currentMode == ReferenceInputMode.none ||
        _currentMode == ReferenceInputMode.book) {
      allowed = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9};
    } else {
      int maxValue;
      String currentText;

      if (_currentMode == ReferenceInputMode.chapter) {
        maxValue = _bibleNavigation.getChapterCount(_chapterBookId);
        currentText = _chapterController.text;
      } else {
        maxValue = _bibleNavigation.getVerseCount(
          _chapterBookId,
          widget.currentChapter,
        );
        currentText = _verseController.text;
      }

      final Set<int> result = {};
      for (int i = 0; i <= 9; i++) {
        String potential = currentText + i.toString();
        int? val = int.tryParse(potential);
        if (val != null && val <= maxValue && val > 0) {
          result.add(i);
        }
      }
      allowed = result;
    }

    if (allowed.length == _enabledDigits.length &&
        allowed.containsAll(_enabledDigits)) {
      return;
    }
    _enabledDigits = allowed;
    _rebuildKeypad();
  }

  void _rebuildKeypad() {
    if (_keypadEntry == null) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _keypadEntry?.markNeedsBuild();
      });
    } else {
      _keypadEntry?.markNeedsBuild();
    }
  }

  Widget _buildKeypad(BuildContext context) {
    final isOpen =
        _currentMode == ReferenceInputMode.chapter ||
        _currentMode == ReferenceInputMode.verse;
    return Positioned.fill(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: AnimatedSlide(
          offset: isOpen ? Offset.zero : const Offset(0, 1),
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          child: Material(
            elevation: 16,
            color: Theme.of(context).scaffoldBackgroundColor,
            child: NumericKeypad(
              isLastInput: _currentMode == ReferenceInputMode.verse,
              enabledDigits: _enabledDigits,
              onDigit: handleDigit,
              onBackspace: handleBackspace,
              onSubmit: handleSubmit,
            ),
          ),
        ),
      ),
    );
  }

  void resetAll() {
    FocusManager.instance.primaryFocus?.unfocus();
    _resetAllInternal();
  }

  @override
  void dispose() {
    _keypadEntry?.remove();
    _keypadEntry = null;
    _bookFocus.removeListener(_onFocusChanged);
    _chapterFocus.removeListener(_onFocusChanged);
    _verseFocus.removeListener(_onFocusChanged);
    _bookFocus.dispose();
    _chapterFocus.dispose();
    _verseFocus.dispose();
    _chapterController.dispose();
    _verseController.dispose();
    super.dispose();
  }

  void handleDigit(int digit) {
    TextEditingController? activeController;
    int maxValue = 999;

    if (_currentMode == ReferenceInputMode.chapter) {
      activeController = _chapterController;
      maxValue = _bibleNavigation.getChapterCount(_chapterBookId);
    } else if (_currentMode == ReferenceInputMode.verse) {
      activeController = _verseController;
      maxValue = _bibleNavigation.getVerseCount(
        _chapterBookId,
        widget.currentChapter,
      );
    }

    if (activeController != null) {
      String newText = activeController.text + digit.toString();
      int? newValue = int.tryParse(newText);

      if (newValue != null && newValue <= maxValue && newValue > 0) {
        setState(() {
          activeController!.text = newText;
        });

        if (_currentMode == ReferenceInputMode.verse) {
          widget.onVerseSelected(newValue);
        }

        bool canAppend = false;
        for (int i = 0; i <= 9; i++) {
          int? nextVal = int.tryParse(newText + i.toString());
          if (nextVal != null && nextVal <= maxValue && nextVal > 0) {
            canAppend = true;
            break;
          }
        }

        if (!canAppend) {
          handleSubmit();
        }
      }
    }
  }

  void handleBackspace() {
    TextEditingController? activeController;
    if (_currentMode == ReferenceInputMode.chapter) {
      activeController = _chapterController;
    } else if (_currentMode == ReferenceInputMode.verse) {
      activeController = _verseController;
    }

    if (activeController != null) {
      final text = activeController.text;
      if (text.isNotEmpty) {
        setState(() {
          activeController!.text = text.substring(0, text.length - 1);
        });

        if (activeController.text.isNotEmpty) {
          if (_currentMode == ReferenceInputMode.verse) {
            int? val = int.tryParse(activeController.text);
            if (val != null) {
              widget.onVerseSelected(val);
            }
          }
        }
      } else {
        if (_currentMode == ReferenceInputMode.verse) {
          _activateMode(ReferenceInputMode.chapter);
        } else if (_currentMode == ReferenceInputMode.chapter) {
          _activateMode(ReferenceInputMode.book);
        }
      }
    }
  }

  void handleSubmit() {
    if (_currentMode == ReferenceInputMode.chapter) {
      int val = int.tryParse(_chapterController.text) ?? 1;
      final bookId = _chapterBookId;
      _confirmedBookId = null;
      widget.onChapterSelected(bookId, val);
      _activateMode(ReferenceInputMode.verse);
    } else if (_currentMode == ReferenceInputMode.verse) {
      int val = int.tryParse(_verseController.text) ?? 1;
      widget.onVerseSelected(val);
      resetAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        Flexible(
          fit: FlexFit.loose,
          child: BookSelector(
            currentBookName: _confirmedBookId == null
                ? widget.currentBookName
                : bookNameFromId(context, _confirmedBookId!),
            currentBookId: _chapterBookId,
            isActive: _currentMode == ReferenceInputMode.book,
            focusNode: _bookFocus,
            onTap: () => _activateMode(ReferenceInputMode.book),
            onChanged: (bookId) {
              _confirmedBookId = null;
              widget.onChapterSelected(bookId, 1);
            },
            onSubmitted: (id) {
              int chapterCount = _bibleNavigation.getChapterCount(id);
              if (chapterCount == 1) {
                widget.onChapterSelected(id, 1);
                _activateMode(ReferenceInputMode.verse);
              } else {
                setState(() {
                  _confirmedBookId = id;
                });
                _activateMode(ReferenceInputMode.chapter);
              }
            },
            onCancel: resetAll,
          ),
        ),
        const SizedBox(width: 8),
        NumberSelector(
          controller: _chapterController,
          currentValue: widget.currentChapter,
          isActive: _currentMode == ReferenceInputMode.chapter,
          focusNode: _chapterFocus,
          enableSwipe: true,
          onTap: () => _activateMode(ReferenceInputMode.chapter),
          onKeyEvent: (event) => _handlePhysicalKey(_chapterFocus, event),
          onPeekNext: () {
            final maxChapters = _bibleNavigation.getChapterCount(
              widget.currentBookId,
            );
            if (widget.currentChapter < maxChapters) {
              return (widget.currentChapter + 1).toString();
            }
            if (widget.currentBookId < 66) return "1";
            return null;
          },
          onNextInvoked: () {
            final maxChapters = _bibleNavigation.getChapterCount(
              widget.currentBookId,
            );
            if (widget.currentChapter < maxChapters) {
              widget.onChapterSelected(
                widget.currentBookId,
                widget.currentChapter + 1,
              );
            } else if (widget.currentBookId < 66) {
              widget.onChapterSelected(widget.currentBookId + 1, 1);
            }
          },
          onPeekPrevious: () {
            if (widget.currentChapter > 1) {
              return (widget.currentChapter - 1).toString();
            }
            if (widget.currentBookId > 1) {
              final prev = widget.currentBookId - 1;
              return _bibleNavigation.getChapterCount(prev).toString();
            }
            return null;
          },
          onPreviousInvoked: () {
            if (widget.currentChapter > 1) {
              widget.onChapterSelected(
                widget.currentBookId,
                widget.currentChapter - 1,
              );
            } else if (widget.currentBookId > 1) {
              final prev = widget.currentBookId - 1;
              widget.onChapterSelected(
                prev,
                _bibleNavigation.getChapterCount(prev),
              );
            }
          },
        ),
        const SizedBox(width: 8),
        NumberSelector(
          controller: _verseController,
          currentValue: widget.currentVerse,
          isActive: _currentMode == ReferenceInputMode.verse,
          focusNode: _verseFocus,
          enableSwipe: false,
          onTap: () => _activateMode(ReferenceInputMode.verse),
          onKeyEvent: (event) => _handlePhysicalKey(_verseFocus, event),
          onPeekNext: () => null,
          onNextInvoked: () {},
          onPeekPrevious: () => null,
          onPreviousInvoked: () {},
        ),
      ],
    );
  }
}
