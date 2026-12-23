# Word Study and Preview on the Root Navigator

- Date: 2026-12-21
- Status: In Review
- Supersedes: None
- Superseded By: [Word Study Sheet and Nested Navigator](2026-12-23-word-study-sheet-nested-navigator.md) (word-study navigation clauses)

# Context

Word study and verse preview used a nested navigator and session state inside
the home screen. The home screen owned visibility flags, restored the reader to
the original location on close, and mounted a floating return pill while the
root reader jumped to an occurrence.

That overlay approach duplicated navigation state, kept underlying routes
alive through offstage/ticker gating, and made stacked word studies share one
session. A preview is ordinary navigation, not a temporary replacement of the
root reader.

# Decisions

> Word-study navigation in decisions 1, 2, and the nested-navigator removal in
> decision 5 is superseded by [Word Study Sheet and Nested Navigator](2026-12-23-word-study-sheet-nested-navigator.md).
> Preview on the root navigator and flash behavior remain in force.

1. **Word study dialogs are ordinary modal routes on the root navigator.**
   Long-pressing a word in any reader opens `WordDetailsDialog` through
   `showDialog`, barrier-dismissible. Each dialog owns its own
   `WordDetailsDialogManager`, so nested dialogs are independent.
2. **Similar verses and preview are root-navigator pages.**
   `SimilarVersesPage` pushes on the root navigator. Tapping an occurrence
   pushes `ReaderView.preview` there, giving reader → dialog → similar verses →
   preview → dialog → … as ordinary navigation. Back unwinds the same stack and
   preserves list and scroll state.
3. **Word study does not move or persist the root reader.** Preview uses an
   ephemeral reader with no session, persistence, or reading-plan chrome.
   Covering a reader pauses its audio through the existing `RouteAware`
   `onCovered` subscription.
4. **Flash marks the end of a dialog.** Closing a `WordDetailsDialog` flashes
   the long-pressed word on the reader that opened it. Preview flashes its
   initial verse through the existing flash system; there is no permanent
   highlight.
5. **Session and preview plumbing is removed.** Word study no longer has
   overlay layers, nested navigators, visibility/session state, search
   context, return pills, or hard-navigation side effects.

# Implementation Notes

- `lib/reader/ui/hebrew_greek_panel/chapter.dart` opens `WordDetailsDialog` on
  the root navigator and flashes the word after the dialog future completes.
- `ReaderView.preview` flashes its initial reference in the ephemeral reader.
- `ReaderViewModel.hardNavigation`,
  `ReaderViewModel.previewReference`, and `HomeManager`'s word-study and
  search-context methods are gone.

# Alternatives

- **Keep the nested navigator overlay.** Preserves the current return-pill
  experience, but continues to duplicate navigation state and cannot stack
  independent dialogs cleanly.
- **Move preview into the root reader and restore it on close.** Avoids a new
  route, but mutates and persists the root reader and forces scroll/list state
  restoration by hand.

# References

- `lib/reader/ui/hebrew_greek_panel/chapter.dart`
- `lib/reader/ui/reader_view.dart`
- `lib/ui/home/word_details_dialog/similar_verses/similar_verses_page.dart`
- `docs/ARCHITECTURE.md`
