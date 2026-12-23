# Word Study Sheet and Nested Navigator

- Date: 2026-12-23
- Status: In Review
- Supersedes: Word-study navigation clauses of [Word Study and Preview on the Root Navigator](2026-12-21-word-study-and-preview-on-root-navigator.md)
- Superseded By: None

# Context

Word study used a root-navigator dialog, so similar verses and preview were
siblings on the root stack and dismissing the dialog meant finding its close
button. The reading plan flow established a shared modal bottom sheet with a
nested navigator for multi-step work. Word study has the same shape: a primary
word view and a pushed occurrences page, with previews still needing to cover
the whole app.

# Decisions

1. **Word study is a modal bottom sheet.** Long-pressing a word opens
   `WordStudySheet` using the shared `ModalBottomSheet` and `NestedNavigator`.
   `WordStudyView` is the sheet's initial inner route. The sheet loads its data
   before presenting; loading failures log and show the existing content error
   without opening the sheet.
2. **Word-study navigation stays inside the sheet.** Similar verses push on the
   nested navigator. Back at `WordStudyView` closes the sheet, while back on
   `SimilarVersesPage` returns to `WordStudyView`. Barrier and drag dismissal
   close the whole sheet.
3. **Preview and parallel translations open on the root navigator.** Preview and
   the parallel translations sheet are lifted above the word-study sheet so
   they cover the full app. This preserves the preview and flash decisions from
   the superseded record: dismissing the sheet flashes the long-pressed word on
   the reader that opened it, preview flashes its initial verse, and there is no
   session or original-reference restore behavior.
4. **Word study owns its slice and state.** `WordStudyView` and
   `WordStudySheet` live under `lib/word_details/ui/`; `WordStudyViewModel`
   owns the loaded word state under `lib/word_details/`.
   `ZoomWrapper` moves to the shared design components so the slice does not
   import from the home slice.
5. **Sheet content does not use a `Scaffold`.** `ModalBottomSheet` provides the
   `Material` surface, `SafeArea`, and a transparent scaffold and flat app-bar
   theme. Nested sheet views lay out an app bar and body in a `Column`, matching
   the reading plan panels, so they do not paint over the sheet background.

# Implementation Notes

- `lib/reader/ui/hebrew_greek_panel/chapter.dart` awaits
  `WordStudySheet.navigateTo` before flashing the word.
- `WordStudyViewModel.create` loads details, gloss, grammar, and lexicon
  meanings before the sheet opens; missing words render empty defaults and omit
  grammar, while missing meanings render the existing empty lexicon.
- `SimilarVersesPage` and its manager stay in the home slice for this change
  and take the word and Strong's code directly.
- `showParallelTranslationsSheet` forces the root navigator so it opens above
  the nested sheet.

# Alternatives

- **Keep the root-navigator dialog.** Avoids a sheet wrapper but keeps the
  dialog chrome and a separate close action instead of matching the reading
  plan's sheet navigation.
- **Push similar verses on the root navigator.** Keeps the occurrences page
  full-screen, but breaks the sheet's back hierarchy and leaves the sheet
  mounted underneath as a sibling route.

# References

- [Word Study and Preview on the Root Navigator](2026-12-21-word-study-and-preview-on-root-navigator.md)
- [Shared Design Foundation](2026-11-27-shared-design-foundation.md)
- `lib/word_details/`
- `lib/design/components/modal_bottom_sheet.dart`
- `lib/design/components/nested_navigator.dart`
