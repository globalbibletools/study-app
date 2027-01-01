# Word Study Bottom Sheet

- Date: 2026-12-23
- Status: In Review
- Supersedes: Word-study navigation clauses of [Word Study and Preview on the Root Navigator](2026-12-21-word-study-and-preview-on-root-navigator.md)
- Superseded By: None

# Context

Word study used a root-navigator dialog with its own close affordance. The
reading plan flow established a shared modal bottom sheet, initially with a
nested navigator for multi-step content inside the sheet. Word study has a
similar shape, but the sheet is a quick lexicon lookup; similar verses is a
separate read-only detail view. Nesting full page chrome inside a modal sheet
mixed page and sheet patterns, needed sheet-scoped color overrides, and made
the sheet own a navigation stack it did not need.

# Decisions

1. **Word study is a simple modal bottom sheet.** Long-pressing a word opens
   `WordStudyBottomSheet` using the shared `ModalBottomSheet`. The sheet loads
   its data before presenting; loading failures log and show the existing
   content error without opening the sheet.
2. **The sheet and word-study view are one widget.** `WordStudyBottomSheet`
   owns the loaded `WordStudyViewModel`, a `BottomSheetHeader` with title and
   trailing copy/similar-verses actions, and the lexicon body. `show` takes
   whether similar verses is available, supplied from the reader's kind:
   root readers enable it, while `ReaderView.preview` disables it so a preview
   word study omits the similar-verses action and previews cannot recurse.
   The sheet uses no `Scaffold`, `AppBar`, or nested navigator. The header
   centers the word title with one trailing action and left-aligns it with two
   or more actions, matching app bar behavior.
3. **Similar verses is a full-screen dialog page route.** The similar verses
   action calls `SimilarVersesPage.navigateTo`, which loads
   `SimilarVersesViewModel` before opening the page and pushes it with
   `MaterialPageRoute(fullscreenDialog: true)` on the root navigator above the
   sheet. Load failures log and show the existing content error without opening
   the page. The sheet stays mounted underneath, so close/back returns to word
   study. `SimilarVersesPage` owns and disposes its view model and uses a
   standard `Scaffold`/`AppBar`.
4. **Preview and parallel translations open above their source route.** Preview
   opens on the root navigator. Parallel translations is a stateless view over
   the similar verses view model, opened from `SimilarVersesPage` through the
   shared `ModalBottomSheet` above the similar-verses route; closing it returns
   to the page. This preserves the preview and flash decisions from the
   superseded record: dismissing the sheet flashes the long-pressed word on the
   reader that opened it, preview flashes its initial verse, and there is no
   session or original-reference restore behavior.
5. **Word study owns its slice and state.** `WordStudyBottomSheet` and
   `WordStudyViewModel` live under `lib/features/word_details/`.
   `SimilarVersesPage`, `SimilarVersesViewModel`, and
   `ParallelTranslationsSheet` live under `lib/features/search/`. `ZoomWrapper`
   lives in the shared design components. `ModalBottomSheet` does not override
   the ambient theme; sheet content has no scaffold/app bar components to
   recolor.

# Implementation Notes

- `lib/reader/ui/hebrew_greek_panel/chapter.dart` awaits
  `WordStudyBottomSheet.show`, passing whether similar verses is available from
  `ReaderViewModel.kind`, before flashing the word.
- `WordStudyViewModel.create` loads details, gloss, grammar, and lexicon
  meanings before the sheet opens; missing words render empty defaults and omit
  grammar, while missing meanings render the existing empty lexicon.
- `BottomSheetHeader` is a shared design component for sheet headers.
  `ModalBottomSheet` supplies the `Material` surface, `SafeArea`, and drag
  handle only.
- `SimilarVersesPage` takes a loaded `SimilarVersesViewModel`, owns and
  disposes it, and serializes its async commands through `SerialQueue`. The
  view model closes the queue before closing translation databases during
  disposal.
- `ParallelTranslationsSheet` is a stateless view listening to the shared
  `SimilarVersesViewModel`; it does not access `getIt`, services, or settings,
  and does not own selection or loading state.

# Alternatives

- **Infer preview context from navigator depth.** Avoids threading the reader
  kind, but couples behavior to an incidental stack shape and breaks when routes
  change.
- **Nested navigator inside the sheet.** Keeps similar verses visually inside
  the sheet, but mixes page app bars and bottom-sheet chrome, requires
  sheet-scoped theme overrides, and adds a second navigation stack for a
  shallow lookup flow.
- **Push similar verses on the nested navigator.** Keeps sheet height, but
  conflicts with Material's single-surface sheet pattern and makes back/close
  semantics ambiguous.

# References

- [Word Study and Preview on the Root Navigator](2026-12-21-word-study-and-preview-on-root-navigator.md)
- [Shared Design Foundation](2026-11-27-shared-design-foundation.md)
- `lib/features/word_details/`
- `lib/features/search/`
- `lib/design/components/modal_bottom_sheet.dart`
- `lib/design/components/bottom_sheet_header.dart`
