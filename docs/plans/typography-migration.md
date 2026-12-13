# Typography Migration

Evidence for the [typography decision](../decisions/2026-11-28-typography-system.md)
and the ordered path from the baseline audit to full adoption. This is a
migration record, not a second decision.

## Baseline evidence

Audited at the branch base (`39ed27e`), before the first pass.

- **`TextTheme`:** 38 reads across 23 files. Only `bodyLarge: 18`,
  `bodyMedium` (Material default), and `titleLarge: 22 bold` were defined; the
  app bar used its own 20 bold and all button families their own family style.
  `lib/design/theme.dart`, 23 files reading `textTheme`.
- **Inline sizes:** 67 `fontSize:` references; 47 numeric literals outside
  `lib/design/` across 20 files; 16 distinct literal sizes: 9, 10, 10.5, 11,
  12, 13.5, 14, 15, 16, 18, 20, 22, 24, 25, 30, 34. Examples:
  `reading_plan/ui/edit_reading_plan_panel.dart` (7), `design/theme.dart` (6),
  `word_details_dialog.dart` (5), `reading_plan_card.dart` (5).
- **Styles and weights:** 82 `TextStyle` constructions in 29 files; 57
  `fontWeight` settings: 33 bold/w700, 9 w600, 8 w500, 3 w400, 1 w300.
- **Font families:** global `sbl`, plus five inline `sbl` overrides and one
  `monospace` for Markdown code. `word_popup.dart`, `search/keyboard.dart`,
  `search/search.dart`, `hebrew_greek_panel/chapter.dart`,
  `about/markdown_viewer.dart`.
- **User scaling:** `baseFontSize` (20) × four persisted scales, referenced 33
  times in 7 files. Reading widgets receive absolute sizes or recompute them
  in `build`. No `TextScaler` integration.
  `services/settings/user_settings.dart`, both panel managers,
  `section_font_size.dart`, `word_details_dialog.dart`.
- **Rendered text paths:** 48 `RichText`/`TextSpan`/`Text.rich`/
  `SelectableText`/`DefaultTextStyle` references, including custom
  `TextPainter` rendering of scripture. `hebrew_greek_panel/text.dart`,
  `verse_list_item.dart`, managers, search, WordDetails.

The baseline confirmed the inventory's three systems and added two details:
the scripture canvas renderer is the only place where type is measured and
painted manually, and the prebuilt search/occurrence spans carry their own
`fontSize`, bypassing `VerseListItem`'s style.

## Weight review

Weight repeated by size rather than by role. The same size appeared at two or
three weights depending on the surface:

- 9–11: bold, w600, w700; progress percentages, badges, calendar labels.
- 12: w400, w500, w600; `bodySmall`, `labelMedium`, calendar/resume/section
  labels.
- 14: w400, w500, bold; `bodyMedium`, `labelLarge`, card labels, word popup.
- 15: w500, bold; `titleSmall`, activity labels, session titles.
- 16: w400, w500, bold; `titleMedium`, form fields, month header, detail title.
- 18: w400, bold; `bodyLarge`, activity totals, keyboard keys.
- 20: w400, w600, bold; `headlineSmall` reading, plan-card title, app bar,
  goal callout.
- 22: w400, bold; `headlineMedium`, `titleLarge`, search keyboard.
- 24: w400, bold; `headlineLarge`, search field, keypad fallback.
- 25: w400; `displaySmall`.
- 26: w300; number stepper.
- 34: w400; `displayLarge`.

The decision record settles this by making weight a property of the role:
`regular` (400), `medium` (500), and `bold` (700) are the only weights.
Different weights at the same size are only legitimate when the text is a
different role, such as 20px scripture (`headlineSmall`, regular) versus the
20px app-bar title (bold).

Migration mapping for the remaining slices:

- `w300` → `regular`, usually by choosing the nearest display role.
- `w600` → `medium` for labels and secondary emphasis; `bold` for primary
  emphasis, card titles, and app-bar titles.
- `FontWeight.normal` → `regular`; `FontWeight.bold` and `w700` → `bold`
  through `TypeScale`.
- Remove weight changes that only express focus or selection, weight overrides
  that restate a role, and child text styles on buttons or app bars.

## First pass (landed)

1. Added `lib/design/typography.dart` with the complete 15-role `TypeScale`
   and the `scaled`/`atSize` composition helpers.
2. Rebuilt `lib/design/theme.dart` from the scale: complete `TextTheme`,
   `sbl` family, brightness text colors, app bar title (`headlineSmall`,
   bold), and button text (`labelLarge`). No typography extension.
3. Migrated `VerseListItem`: verse text uses `headlineSmall` with the
   caller's size; reference, badge, and parallel translation use
   `titleSmall`, `labelSmall`, and `bodyMedium`.
4. Migrated reading chapter titles to `displayMedium`; Hebrew/Greek reading
   text to `headlineSmall` with the user size; verse numbers and reading popup
   to `bodyMedium` with the existing 0.7 ratio; Bible reading base to
   `headlineSmall`; footnotes to `bodyLarge`.
5. Migrated `WordDetailsDialog`: header `displayMedium`; grammar
   `bodyMedium`; gloss and grammar dialog `headlineLarge`, all fixed. Only
   lexicon content uses `headlineLarge` × `wordDetailsFontScale`, with the
   lemma at ×1.5. The pinch gesture is scoped to the lexicon section.
6. Added `test/design/typography_test.dart` covering every role, both
   brightnesses, app bar/button roles, the composition helpers, the three
   weight tokens, and the `UserSettings.baseFontSize`/reading-role invariant.
7. Replaced ad-hoc weights with the three tokens where the intent was already
   clear: removed the tappable-reference and focused-input weight flips, the
   redundant Markdown h2 bold and table-head `w600`, and the separate
   reading-plan app-bar 20/`w600` style in favor of the app-bar theme.

## Migration order and risk

1. **Theme + `TypeScale` + tests.** Low. Complete `TextTheme` changes
   previously unstyled text from Material defaults to the named role; line
   heights become explicit. Covered by theme tests. **Landed.**
2. **`VerseListItem` + reading chapter text/titles.** Medium. Line height and
   Hebrew glyph spacing are visible; the role sizes match the old values, and
   the reading size remains user-controlled. **Landed.**
3. **`WordDetailsDialog`.** Medium. Header, grammar, and gloss now use fixed
   roles; only the lexicon section scales. **Landed.**
4. **Search and occurrence result headers, search field, keyboard.** Low.
   Replace fixed 20/24/18/22 with `headlineSmall`, `headlineLarge`,
   `bodyLarge`, `headlineMedium`; remove prebuilt-span `fontSize` so
   `VerseListItem` owns the role.
5. **Reading-plan surfaces.** Medium. `edit_reading_plan_panel.dart` (7),
   `reading_plan_card.dart` (5), `day_activity_log_panel.dart` (3),
   `calendar_view.dart` (3), `book_completed_overlay.dart` (3),
   `reading_plan_detail_panel.dart` (2). Map 34→`displayLarge`, 25→
   `displaySmall`, 20→`headlineSmall`, 18→`bodyLarge`, 16→`titleMedium`,
   15→`titleSmall`, 14→`bodyMedium`, 12→`bodySmall`/`labelMedium`, 10–11→
   `labelSmall`; collapse `w300`/`w600` per the weight mapping above and remove
   button-child weights. Check `reading_plan_card`'s 9px label and
   `book_completed_overlay` line heights visually.
6. **Settings, About/Markdown, download, Changelog, audio, messaging.** Low to
   medium. Mostly already on `textTheme`; remove remaining inline sizes and
   the `monospace` exception only where a code role is actually needed.
7. **`word_popup.dart`, search keyboard, scripture canvas.** Medium. Remove
   the inline `sbl` overrides now that theme roles carry the family; keep
   semantic contrast colors for the color decision. The canvas checkbox
   badge's 0.4 ratio and popup metrics are domain geometry, not type roles.
8. **Enforcement.** Low value until 4–7 are done. Add the Phase 3 raw-
   `fontSize` and raw-`fontWeight` lint/goldens after the slice migrations; see
   `design-system-plan.md`.

## Deliberate non-goals

- No big-bang restyle. The scale records current choices; differing values are
  collapsed only to the nearest role where the variation was accidental.
- No change to `baseFontSize` (20), slider ranges (10–60), persistence keys,
  or pinch-zoom behavior.
- No global `TextScaler` integration yet. That remains Phase 5; the role/size
  split is the foundation it needs.
- No semantic color work. Scripture text now inherits theme color, but the
  checkbox/popup hardcoded whites stay until the color decision covers them.
