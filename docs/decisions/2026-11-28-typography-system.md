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

   - `displayLarge`: 34, 1.41, 400
   - `displayMedium`: 30, 1.47, 400
   - `displaySmall`: 25, 1.44, 400
   - `headlineLarge`: 24, 1.50, 400
   - `headlineMedium`: 22, 1.45, 400
   - `headlineSmall`: 20, 1.40, 400
   - `titleLarge`: 22, 1.45, 400
   - `titleMedium`: 16, 1.50, 500
   - `titleSmall`: 15, 1.60, 500
   - `bodyLarge`: 18, 1.56, 400
   - `bodyMedium`: 14, 1.43, 400
   - `bodySmall`: 12, 1.67, 400
   - `labelLarge`: 14, 1.43, 500
   - `labelMedium`: 12, 1.67, 500
   - `labelSmall`: 11, 1.45, 500

   Each line is size, height, weight. Line heights target a 4px line box; the
   stored height is `line box / font size`, rounded to two decimals.

   To add or change a role, choose a leading target by use: display/headline
   1.15–1.25, titles/labels 1.25–1.35, UI body 1.33–1.43, and multi-line
   reading or scripture 1.40–1.50. Pick the smallest 4px multiple at or above
   the target. Multi-line text must also meet the font's natural box; Noto
   Sans and Noto Serif are 1.362× the font size (ascent 1.069, descent 0.293),
   and SBL is 1.25× (ascent 0.871, descent 0.379). All roles now clear the
   Noto natural box. Arabic fallback faces are taller still (Noto Sans Arabic
   2.112×, Noto Naskh Arabic 1.703×); verify rendered lines do not clip when
   styling Arabic fallback runs. `bodyLarge` stays 18; the scale collapses
   observed sizes onto these roles.

2. **`ThemeData` owns UI typography; a `ScriptureTypography` extension sets
   the scripture and Hebrew/Greek faces.** The theme applies `Noto Sans` with
   the `Noto Sans Arabic` fallback and brightness colors to
   `TypeScale.textTheme`; the app-bar title uses Material's default
   `titleLarge`, and buttons use `labelLarge`. The same scale also needs two
   other faces that cannot coexist with the UI face in one `TextTheme`, so
   both themes register a `ScriptureTypography` extension derived from
   `TypeScale.textTheme`: `hebrewGreek` applies `sbl` with no fallback, and
   `bible` applies `Noto Serif` with the `Noto Naskh Arabic` fallback. Same
   roles, sizes, and weights; only the face swaps. Read them through
   `context.scriptureTypography`. Every slot is populated, so unstyled text
   inherits an intentional role.

3. **User scaling preserves the role and overrides only size.** Call
   `TypeScale.scaled` with a per-surface scale, or `TypeScale.atSize` with a
   computed absolute size. `baseFontSize × scale` stays in `UserSettings` and
   the surface managers; it is not baked into `ThemeData`. Font-size settings
   store scale multipliers in the range 0.8x–1.5x on a 0.1 step (seven slider
   divisions), not resolved point sizes. `UserSettings` clamps and snaps every
   scale to the nearest tenth within those bounds on read and write, and
   falls back to 1.0 for missing, wrong-type, or non-finite values, so sliders,
   pinch commits, and settings saves share the same effective value.

   - Hebrew/Greek reading: `headlineSmall` (20), `hebrewFontScale` /
     `greekFontScale`
   - Bible panel reading: `headlineSmall` (20), `bibleFontScale`
   - Verse numbers and reading popup: `bodyMedium` (14), same language scale
     (0.7 ratio)
   - Word study title: `titleLarge` (22), fixed (Hebrew/Greek face)
   - Word study grammar: `bodySmall` (12), fixed, formatted inline
   - Word study gloss: `bodyMedium` (14), fixed
   - Lexicon content: `bodyMedium` (14) × `wordDetailsFontScale`; lemma uses
     the Hebrew/Greek `bodyMedium` face at the same scale
   - Lexicon text-size setting base: `bodyMedium` (14), while reading
     `baseFontSize` stays 20
   - Search and occurrence results: `headlineSmall` (20), fixed

   Only lexicon content responds to the Lexicon text-size setting. The pinch
   gesture is scoped to the lexicon section and uses the shared 0.8–1.5 scale
   bounds; it stays visually continuous during the gesture and commits the
   snapped effective scale when it ends.

   Settings-page previews show full words scaled from the surface's fixed
   base: Hebrew/Greek/Bible use `headlineSmall` (20), and Lexicon uses
   `bodyMedium` (14). Hebrew previews `דָּבָר`, Greek previews `λόγος`, and
   Bible/Lexicon preview the localized `textSizePreviewWord`.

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

- Read UI roles from `Theme.of(context).textTheme`; do not construct them.
- Use `context.scriptureTypography.bible` for scripture and
  `context.scriptureTypography.hebrewGreek` for Hebrew/Greek. The keyboard and
  reading word popup keep their literal `'sbl'`.
- Use `TypeScale.scaled`/`atSize` for user-controlled text, including
  `TextPainter`/`TextSpan` paths. `ZoomWrapper` scales the ambient `TextTheme`
  with `TypeScale.scaledTextTheme` and passes it to its builder so surfaces
  select roles from it instead of scaling styles inline.
- Font-scale normalization lives only in `UserSettings` getters and setters.
  View models, widgets, and `ZoomWrapper` pass raw scales and read effective
  values through settings.
- `ReaderSettingsViewModel` subscribes to `UserSettings.changes` so settings
  saved on the settings page update the reader without a restart.
- The bundled Noto families are variable TTFs registered without weight
  entries, so `fontWeight` drives the `wght` axis. Noto Naskh Arabic stands in
  for the scripture Arabic fallback because no Noto Serif Arabic exists
  upstream.

# Alternatives

- **Inline sizes only:** leaves no single source and repeats values per
  surface.
- **A typography extension for the default UI face:** `TextTheme` already has
  a slot for every role; `ScriptureTypography` exists only to hold the
  alternative faces that cannot coexist with the UI face in one `TextTheme`.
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
- `lib/design/typography.dart`, `lib/design/scripture_typography.dart`,
  `lib/design/theme.dart`
