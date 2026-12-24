# Reading Plan Bottom Sheet and Dialog Pages

- Date: 2026-12-23
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

The reading plan flow used a modal bottom sheet with a nested navigator and a
set of panel widgets that drew their own `ReadingPlanAppBar` over a sheet
surface. Navigation inside the sheet mixed page chrome with bottom-sheet
chrome, required transparency overrides on the app bar, and made back and
close behavior depend on a second navigation stack. The sheet is a simple plan
list; the detail, edit, book-list, day-log, and backup views are full-screen
tasks that fit the app's normal page navigation.

# Decisions

1. **The plans sheet is one simple bottom sheet.** `ReadingPlanBottomSheet`
   combines the former `ReadingSheet` and `ReadingPlanPanel`. Its static
   `show` loads `ReadingPlanSheetViewModel` before presenting the shared
   `ModalBottomSheet`; load failures log and show the existing content error
   without opening the sheet. The sheet renders a `BottomSheetHeader` with the
   reading plans title and the backup/restore action only, followed by the plan
   cards and create button. It has no nested navigator, `Scaffold`, `AppBar`, or
   back button.
2. **Reading plan pages are full-screen dialog routes on the root navigator.**
   `ReadingPlanDetailView`, `EditReadingPlanView`, `EditBookListView`,
   `DayActivityLogView`, and `BackupRestoreView` keep their static
   `navigateTo` helpers. Each loads its view model before pushing
   `MaterialPageRoute(fullscreenDialog: true)` on the root navigator, keeping
   the loading-error messenger behavior. Routes pushed between pages (edit
   from detail, book list from edit, day log from detail) use the same root
   navigator stack. The sheet stays mounted underneath, so closing a page
   returns to the plans list and back at the sheet root closes the sheet.
3. **Page views use standard page chrome.** Each page view renders a standard
   `Scaffold` and `AppBar` with `centerTitle: false`, a left-aligned title, and
   its existing actions. Standard `AppBar` leading follows the route type:
   full-screen dialog routes show a close button, and pushed non-dialog routes
   show a back arrow. `ReadingPlanAppBar` is removed.
4. **Navigation preserves session start and summary refresh.** Starting or
   resuming from a plan card pops the sheet. Starting or resuming from detail
   unwinds the detail/page stack and the sheet back to the reader. Returning
   from detail, edit, or backup/restore refreshes the plan summaries.
5. **View model lifetimes follow their route.** Page view models are disposed
   when their routes pop. The sheet view model stays alive while pages are
   mounted above it, and each view model ignores stale async completions after
   disposal.
6. **`NestedNavigator` is removed.** With word study and the reading plan flow
   both using root-navigator dialog pages, the shared `NestedNavigator`
   component has no remaining callers and is deleted.

# Implementation Notes

- `lib/reading_plan/ui/reading_plan_bottom_sheet.dart` owns the combined sheet
  and its `show` entry point.
- `lib/reading_plan/ui/reading_plan_sheet_view_model.dart` holds the sheet
  view model; the page view model class names are unchanged.
- Page files are `reading_plan_detail_view.dart`, `edit_reading_plan_view.dart`,
  `edit_book_list_view.dart`, `day_activity_log_view.dart`, and
  `backup_restore_view.dart`.
- `lib/design/components/modal_bottom_sheet.dart` supplies the sheet surface,
  safe area, and drag handle. `BottomSheetHeader` centers the title with one
  trailing action.
- `ReaderAppBar` opens the sheet with `ReadingPlanBottomSheet.show`.

# Alternatives

- **Nested navigator inside the sheet.** Keeps every reading plan page inside
  the sheet, but mixes page app bars and bottom-sheet chrome, forces
  transparency overrides, and couples back behavior to a nested stack.
- **Keep panels as columns with `ReadingPlanAppBar`.** Avoids touching page
  chrome, but keeps a per-slice app bar copy and prevents the views from
  behaving like normal full-screen pages.
- **Push pages on the sheet's context navigator.** Would replace the nested
  navigator with another stack below the sheet route or cover the sheet in
  unexpected ways; the root navigator keeps page and sheet lifecycle clear.

# References

- [Word Study Bottom Sheet](2026-12-23-word-study-bottom-sheet.md)
- [Shared Design Foundation](2026-11-27-shared-design-foundation.md)
- `lib/reading_plan/ui/reading_plan_bottom_sheet.dart`
- `lib/design/components/modal_bottom_sheet.dart`
- `lib/design/components/bottom_sheet_header.dart`
