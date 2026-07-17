# Mobile Design System Foundation — Design

**Date:** 2026-07-17
**Status:** Approved (pending user review)
**Slice:** 1 of 6 in the mobile screen-fidelity programme
**Scope:** `mobile/lib/core/theme/`, `mobile/lib/core/widgets/`, `mobile/lib/main.dart`

## Problem

All 41 mobile screens are implemented (68 `*Screen` classes, ~9,200 lines, no stubs), yet they read as
unprofessional. The cause is not the individual screens — it is the absence of a design system beneath
them.

Measured against the current `mobile/` tree:

| Signal | Count | Consequence |
| --- | --- | --- |
| `Theme.of(context)` usages | 0 | `app_theme.dart` is dead code; nothing reads the theme |
| Inline `TextStyle(...)` | 426 | No typography scale; every text style re-invented per screen |
| Hardcoded `0xFF…` colors | 203 | `AppColors` routinely bypassed |
| `AppColors.light*` vs `AppColors.dark*` | 264 vs 0 | Dark mode unimplemented in every screen |

`app_theme.dart` is a 47-line stub: no `textTheme`, no button/input/card themes. Every screen therefore
improvises its own spacing, radii, weights and colors. That drift *is* the unprofessional appearance.
Restyling screens individually without fixing this regenerates the drift on every new screen.

### Live bug: dark mode

`main.dart` passes `darkTheme: AppTheme.dark` but never sets `themeMode`. Flutter defaults to
`ThemeMode.system`, so a user whose device is in dark mode gets the dark `#0B0B12` scaffold while every
screen still paints near-black `lightTextPrimary` (`#1A1A2E`) text onto it. Dark-mode users see an
unreadable app today.

### The dark theme was fabricated from prototype chrome

The approved design (`Design/ServLocal App (standalone).html`) contains **no dark mode**: zero
`prefers-color-scheme`, zero theme toggle, zero `data-theme`. The existing dark palette was scraped from
the prototype's *presentation chrome* — the fake phone frame and its gallery captions — and relabelled as
an app theme:

- `AppColors.darkBackground = #0B0B12` is the **phone mockup's bezel** (`width:412px;background:#0B0B12`).
  Verified: it appears in **zero** frame-scoped surfaces across all 41 screens.
- `AppColors.darkBorder = #3A4254` is the gallery caption color. *Correction:* this hex **is** also used
  inside the phone frames as a slate text color (85 occurrences), so the color is legitimate — but its
  mapping to a "dark border" role is not.

The misleading comment in `app_theme.dart` blaming the platform font for the mismatch is inaccurate and
will be removed. Both Inter and Poppins are correctly bundled (`assets/fonts/`, real files: Inter-Variable
876 KB, Poppins 4×~157 KB) and correctly declared in `pubspec.yaml`. Fonts were never the problem.

## Approved Decisions

These were settled during brainstorming and are binding for this slice:

1. **Design-system-first.** Build the foundation, then refactor screens onto it (slices 2–6).
2. **Drop dark mode.** Delete `AppColors.dark*` and `AppTheme.dark`; pin `themeMode: ThemeMode.light`.
   The approved design is light-only; a dark mode should be *designed* before it is built, not
   reverse-engineered from a mockup's bezel.
3. **UI-only.** Screens keep rendering from `dummy_data.dart`. API wiring is a later, separate slice.
4. **Normalize the type scale** into 7 clean roles rather than reproducing the design's 14-step scale
   with half-pixel sizes.

### Accepted deviation from the design

The user asked for both "exactly according to the design" and "highly professional". These conflict on
the type scale, and *professional* was chosen. This is a deliberate, approved deviation, recorded here so
it is not later mistaken for drift:

- The design uses 14 sizes including deliberate half-pixels (`12.5px` ×176, `13.5px` ×112, `11.5px` ×60,
  `14.5px` ×28). Normalizing to 7 roles shifts text slightly on most screens.
- Benefit: the design uses `11px` text 147 times and `11.5px` 60 times, below comfortable mobile
  legibility. A 12px floor measurably improves accessibility.

## Design Tokens

All values below were extracted from the approved prototype, **scoped to the 41 phone frames** so that
gallery chrome (bezel, captions, frame shadow) is excluded. The frame shadow
`rgba(11,11,18,0.45) 0 30px 60px -20px` occurs exactly 41 times — once per frame — and is chrome, not an
app token. It is excluded.

### Colors (`app_colors.dart`)

Light-only. Renamed semantically — with no second mode, the `light*` prefix carries no information.

```
// Brand
teal          #0097A7   // 91 surface uses, 103 text uses
tealDark      #00838F   // gradient partner
green         #22C55E   // 13 surface, 42 text
greenDark     #15803D   // 21 text

// Surfaces
background    #F5F7FA   // 150  scaffold
surface       #FFFFFF   // 204  cards
surfaceSubtle #F8FAFC   //  38  inputs / inset
surfaceMuted  #F0F2F5   //  16
surfaceInk    #1A1A2E   //  43  dark badges / pills

// Text
textPrimary   #1A1A2E   // 470
textSecondary #6B7280   // 188
textTertiary  #9AA3B2   // 183
textSlate     #3A4254   //  85
textDisabled  #C2C8D2   //  32
onPrimary     #FFFFFF   // 166

// Borders
border        #E6EAF0   //  52
borderSubtle  #EEF1F5   //  95

// Semantic tints
successTint   rgba(34,197,94,0.12)    // 31
tealTint      rgba(0,151,167,0.10)    // 23
infoTint      #E8F0FF                 // 15
warningTint   #FFF6DA                 // 13
successSolid  #E5F7EC                 //  9

// Status
error         #EF4444   // 20
warningDark   #B45309   //  9
```

`rgb(0,0,238)` (16 occurrences) is the browser's default unstyled-link blue — a prototype artifact, not a
token. Excluded.

### Typography (`app_typography.dart`)

Inter = body (1073 uses). Poppins = display/headings (386 uses). Rounding rule: **nearest step, ties round
up** — never make text smaller than the design.

| Role | Size | Font | Weight | Absorbs |
| --- | --- | --- | --- | --- |
| `displayLarge` | 26 | Poppins | 700 | 24–26 |
| `displayMedium` | 22 | Poppins | 700 | 20–22 |
| `titleLarge` | 18 | Poppins | 600 | 17–18 |
| `titleMedium` | 16 | Poppins | 600 | 15–16 (headings) |
| `bodyLarge` | 16 | Inter | 400 | 15–16 (prose) |
| `bodyMedium` | 14 | Inter | 400 | 13–14.5 |
| `labelSmall` | 12 | Inter | 600 | 11–12.5 |

Design weights observed: 400 (593), 700 (467), 600 (323), 800 (68), 500 (9). `800` is retained only for
large display numerals via an explicit `.w800` override; `500` (9 uses) folds into 600.

### Spacing (`AppSpacing`)

The design's real gaps are 4, 5, 6, 8, 9, 10, 11, 12, 13, 14 and padding 10–16 — i.e. drifty in the same
way as typography. The current `AppSpacing` (4/8/16/24/32) matches this poorly.

Applying the same normalization principle the user approved for type, spacing becomes a **4pt grid**:

```
xs 4    sm 8    md 12    lg 16    xl 20    xxl 24    xxxl 32
```

Rounding: 5→4, 6→8, 9→8, 10→12, 11→12, 13→12, 14→16, 15→16.

> **Flag for review:** this loosens some tight clusters — the design's 6px gap (72 uses) and 10px gap (65
> uses) become 8px and 12px, slightly changing density. This follows the approved type decision by
> analogy rather than by explicit instruction. Say so if you would rather keep 6 and 10 as literal steps.

### Radii (`AppRadius`)

Kept at the design's literal values — these are not drifty, and the pill is the design's signature.

```
pill 99   // 245 uses — dominant
card 14   //  97  most common non-pill radius
lg   16   //  56
md   12   //  71  (also absorbs 11 ×69, 13 ×44)
sm    6   //  45
```

`36px`/`46px` are avatar circles, expressed via `Avatar` sizing rather than a radius token.

### Elevation (`AppShadows`)

```
card     rgba(16,24,40,0.05) 0 2px  8px          // 40 uses
cardAlt  rgba(16,24,40,0.04) 0 2px  8px          // 21
tealGlow rgba(0,151,167,0.55) 0 10px 24px -8px   // 10 — primary CTA
```

## Components (`core/widgets/`)

Each is a small, focused widget with a single purpose and a typed API, consuming only tokens — never
literals. These are what actually eliminate the drift.

| Widget | Purpose |
| --- | --- |
| `PrimaryButton` | Teal pill CTA + `tealGlow`; loading & disabled states |
| `SecondaryButton` | Outlined / ghost pill |
| `AppTextField` | Label + icon + hint + error; `surfaceSubtle` fill |
| `AppCard` | White surface, `AppRadius.card`, `AppShadows.card` |
| `Pill` | Tinted status chip (Verified / BG Checked / Available now) |
| `AppFilterChip` | Selectable filter (Explore, Job Board) |
| `SectionHeader` | Title + trailing "See all" |
| `Avatar` | Initials or image; sizes sm/md/lg (36/46) |
| `WorkerCard` | Composed worker row — the most repeated unit in the app |
| `AppBottomNav` | Home / Explore / Messages / Account |

## Architecture

```
lib/core/theme/
  app_colors.dart        tokens only, light-only, semantic names
  app_typography.dart    the 7 roles → TextStyle
  app_spacing.dart       AppSpacing, AppRadius, AppShadows
  app_theme.dart         ThemeData: textTheme + component themes
lib/core/widgets/        shared components above
```

`app_theme.dart` gains real component themes: `textTheme`, `elevatedButtonTheme`,
`outlinedButtonTheme`, `inputDecorationTheme`, `cardTheme`, `chipTheme`, `appBarTheme`,
`navigationBarTheme`, `dividerTheme`. After this slice, a screen should be able to render correctly with
zero local `TextStyle` and zero hex literals.

## Testing

- **Token tests** — assert the scale exists and `AppTheme.light` wires `textTheme`/component themes.
- **Widget tests** — one per component: renders, honours disabled/loading, exposes semantics.
- **Regression guard** — a test asserting `AppTheme` exposes no dark variant, so the fabricated dark theme
  cannot silently return.
- **Existing tests** — 6 auth widget test files exist and are expected to break as screens refactor in
  slice 2, not this slice. This slice must leave `flutter test` green.

## Verification

Flutter runs locally with Chrome as a device (`flutter devices` confirms Chrome + Edge + Windows).
Verification is visual, not code-inspection:

1. `flutter analyze` clean; `flutter test` green.
2. Run the app in Chrome at 412px — the prototype's frame width — beside the prototype at
   `http://localhost:5500` (launch config `design-app` already exists).
3. Compare a component gallery against the prototype's rendering of the same elements.

## Out of Scope

- Screen refactors (slices 2–6).
- API wiring; `dummy_data.dart` stays.
- Dark mode (deleted, not deferred — would require design first).
- The `Design/ServLocal Admin` and `Design/ServLocal Website` prototypes; `admin/` and `website/` do not
  exist.
- Any change to `backend/`.

## Success Criteria

- `AppColors.dark*`, `AppTheme.dark` deleted; `themeMode: ThemeMode.light` pinned; dark-mode bug gone.
- `app_theme.dart` exposes a full `textTheme` + component themes.
- All 10 components exist, tested, built from tokens only.
- `flutter analyze` clean, `flutter test` green.
- Component rendering matches the prototype at 412px on visual comparison.
- Foundation is sufficient that a slice-2 auth screen needs no local `TextStyle` or hex literal.

## Programme Context — Remaining Slices

Each gets its own spec + plan after this one lands and is visually verified.

| Slice | Screens | Design refs |
| --- | --- | --- |
| 2. Auth | 6 | A, B, C, E, J, O |
| 3. Client core | 4 | 01, S, 02, 03 |
| 4. Client booking + jobs | 7 | 04a, 04b, 04c, D, Z1, Z2, I |
| 5. Client account + messaging | 8 | 06, P, Q, R, K, T, G, 05 |
| 6. Worker | 16 | 07, 08, 08b, F, 09, H, Z3, Z4, U, L, N, M, V, W, X, Y |

Total 41, matching the approved design's inventory. The router already defines 47 routes covering these,
so routing work is not expected in slices 2–6.
