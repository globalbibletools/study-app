# Typography System

- Date: 2026-11-28
- Status: In Review
- Supersedes: None
- Superseded By: None

# Context

Typography had three competing systems: a partially defined `TextTheme`,
inline `fontSize`/`TextStyle` values, and per-surface user scaling that passed
absolute sizes into widgets. Sizes, weights, and families were repeated and
inconsistent, and user-adjusted scripture text bypassed the theme. The
migration evidence and sequence are in the
[typography migration plan](../plans/typography-migration.md).

# Decisions

1. **One named type scale fills the fifteen `TextTheme` slots.**
   `TypeScale` in `lib/design/typography.dart` defines the only sizes, line
   heights, and weights. Light and dark share metrics; only colors differ.

   - `displayLarge`: 34, 1.18, 400
   - `displayMedium`: 30, 1.20, 400
   - `displaySmall`: 25, 1.28, 400
   - `headlineLarge`: 24, 1.33, 400
   - `headlineMedium`: 22, 1.27, 400
   - `headlineSmall`: 20, 1.40, 400
   - `titleLarge`: 22, 1.27, 400
   - `titleMedium`: 16, 1.50, 500
   - `titleSmall`: 15, 1.33, 500
   - `bodyLarge`: 18, 1.33, 400
   - `bodyMedium`: 14, 1.43, 400
   - `bodySmall`: 12, 1.33, 400
   - `labelLarge`: 14, 1.43, 500
   - `labelMedium`: 12, 1.33, 500
   - `labelSmall`: 11, 1.45, 500

   Each line is size, height, weight. Line heights target a 4px line box; the
   stored height is `line box / font size`, rounded to two decimals.

   To add or change a role, choose a leading target by use: display/headline
   1.15–1.25, titles/labels 1.25–1.35, UI body 1.33–1.43, and multi-line
   reading or scripture 1.40–1.50. Pick the smallest 4px multiple at or above
   the target. Multi-line text must also meet the font's natural box; SBL is
   1.25× the font size (ascent 0.871, descent 0.379). `displayLarge` (34/40)
   and `displayMedium` (30/36) are below that and must remain single-line;
   raise them to 44 and 40 if they can wrap. `bodyLarge` stays 18; the scale
   collapses observed sizes onto these roles.

2. **`ThemeData` is the access channel; no typography `ThemeExtension`.**
   The theme applies `sbl` and brightness colors to `TypeScale.textTheme`. The
   app-bar title uses Material's default `titleLarge`; buttons use
   `labelLarge`. Every slot is populated, so unstyled text inherits an
   intentional role.

3. **User scaling preserves the role and overrides only size.** Call
   `TypeScale.scaled` with a per-surface scale, or `TypeScale.atSize` with a
   computed absolute size. `baseFontSize × scale` stays in `UserSettings` and
   the surface managers; it is not baked into `ThemeData`.

   - Hebrew/Greek reading: `headlineSmall` (20), `hebrewFontScale` /
     `greekFontScale`
   - Bible panel reading: `headlineSmall` (20), `bibleFontScale`
   - Verse numbers and reading popup: `bodyMedium` (14), same language scale
     (0.7 ratio)
   - Word study header: `displayMedium` (30), fixed
   - Word study grammar: `bodyMedium` (14), fixed
   - Word study gloss: `headlineLarge` (24), fixed
   - Word study grammar dialog: `headlineLarge` (24), fixed
   - Lexicon content: `headlineLarge` (24) × `wordDetailsFontScale`; lemma
     ×1.5
   - Search and occurrence results: `headlineSmall` (20), fixed

   Only lexicon content responds to the Lexicon text-size setting. The pinch
   gesture is scoped to the lexicon section.

4. **Generic typography lives in `lib/design/`; domain policy does not.**
   `TypeScale`, `scaled`, and `atSize` know nothing about scripture. Scripture
   base sizes and per-surface ratios stay in the settings and reading slices.

5. **Weight belongs to the role; only three weights are permitted.**
   `regular` (400), `medium` (500), and `bold` (700). Display, headline,
   `titleLarge`, and body roles are regular; `titleMedium`, `titleSmall`, and
   labels are medium. Choose a role rather than setting weight. Do not use
   `w300`, `w600`, or `FontWeight.normal`. Focus and selection use color, not
   weight. Buttons and app bars take their styles from the theme, not their
   children. Genuine emphasis uses `TypeScale.bold` or `TypeScale.medium`.

6. **Text color is part of the role.** Scripture, verse numbers, popup, and
   word-study text use theme colors. Hardcoded white on the reading checkbox
   and popup background is semantic contrast, not typography, and remains for
   the color decision.

7. **Adopt opportunistically, not as a restyle.** Existing literal sizes
   migrate as slices are touched. New surfaces start by choosing an existing
   role; if none fits, revisit this decision rather than adding a literal or a
   second scale.

# Implementation Notes

- Read roles from `Theme.of(context).textTheme`; do not construct them.
- Use `TypeScale.scaled`/`atSize` for user-controlled text, including
  `TextPainter`/`TextSpan` paths.

# Alternatives

- **Inline sizes only:** leaves no single source and repeats values per
  surface.
- **A typography `ThemeExtension`:** `TextTheme` already has a slot for every
  role; extensions are reserved for families with no native slot.
- **Bake user sizes into `ThemeData`:** rebuilds on zoom, couples unrelated
  surfaces, and cannot express per-surface scales.
- **One global scripture size:** removes the per-surface settings.
- **Scripture roles and ratios in `lib/design/`:** violates the
  no-domain-vocabulary rule.
- **Keep `bodyLarge` at 20 or move the reading base to 18:** restyles existing
  consumers or the default scripture size.
- **Weight by size:** sizes repeat across roles, and callouts need emphasis at
  content sizes.
- **Big-bang migration:** couples unrelated visual regressions.

# References

- [Typography migration plan](../plans/typography-migration.md)
- [Design Token Mechanism](2026-11-27-design-token-mechanism.md)
- [Shared Design Foundation](2026-11-27-shared-design-foundation.md)
- [Design system plan](../plans/design-system-plan.md)
- `lib/design/typography.dart`, `lib/design/theme.dart`
