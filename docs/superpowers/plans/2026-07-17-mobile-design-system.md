# Mobile Design System Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the design-system foundation (tokens + real theme + 10 shared widgets) that the 41 mobile screens will be refactored onto in slices 2–6, and remove the fabricated dark theme that currently breaks the app for dark-mode users.

**Architecture:** Four token files under `lib/core/theme/` (colors, typography, spacing/radius/shadows, theme) plus focused widget files under `lib/core/widgets/`. Tokens are extracted from the approved prototype scoped to its 41 phone frames, so gallery chrome is excluded. `app_theme.dart` becomes a real `ThemeData` with a `textTheme` and component themes; `main.dart` pins `ThemeMode.light`. No screen layout is reworked in this slice.

**Tech Stack:** Flutter (Dart, SDK ^3.9.0), Material 3, `flutter_test`, `mocktail`. Fonts Inter (variable) + Poppins already bundled in `assets/fonts/` and declared in `pubspec.yaml`.

**Spec:** `docs/superpowers/specs/2026-07-17-mobile-design-system-design.md`

## Global Constraints

- **Working directory is `mobile/`.** Every `flutter` command runs there.
- **Light mode only.** The approved design has no dark mode. Never reintroduce `AppColors.dark*` or `AppTheme.dark`.
- **UI-only.** Do not touch `backend/`. Do not wire any screen to the API. `lib/core/api/dummy_data.dart` stays exactly as-is.
- **No screen refactors in this slice.** Task 1 renames token identifiers inside screen files mechanically; that is a rename, not a redesign. No screen's layout, spacing, or widget tree may change in this slice.
- **Baselines (measured 2026-07-17, must not regress):**
  - `flutter test` → **47 tests passing**.
  - `flutter analyze` → **18 issues**, all `deprecated_member_use` infos for `withOpacity` in screen files. Slice 1 must not increase this count. Fixing them belongs to slices 2–6 when those screens are refactored.
- **Tokens only.** After this slice, `lib/core/widgets/` must contain zero hex literals — everything comes from the token files.
- **`withOpacity` is deprecated.** Use `Color.withValues(alpha: …)` or a `const` ARGB literal in all new code.
- **Commit after every task.** Do not batch commits.

## Corrections To The Spec (measured, authoritative)

The spec was written before component geometry was measured in the browser. Where this plan and the spec disagree, **this plan is correct** — these values were read off the rendered prototype:

1. **`PrimaryButton` is NOT a pill.** The spec says "Teal pill CTA". Measured, the primary CTA is `border-radius: 14px`, height 55–57, Poppins 16/700, shadow `rgba(0,151,167,0.55) 0 10px 24px -8px`. The 245 uses of `99px` radius are badges/chips/avatars — the `Pill` widget — not buttons.
2. **`flutter analyze` is not clean at baseline.** The spec's success criterion "analyze clean" is unachievable in slice 1; the real target is "no new issues beyond the 18 baseline infos".
3. **`AppColors.warning`, `warningDark`, `info` are dead** (0 usages). They are dropped, not renamed.

## File Structure

| File | Responsibility |
| --- | --- |
| `lib/core/theme/app_colors.dart` | **Modify.** Light-only semantic color tokens. |
| `lib/core/theme/app_typography.dart` | **Create.** The 7 type roles. |
| `lib/core/theme/app_spacing.dart` | **Create.** `AppSpacing`, `AppRadius`, `AppShadows`. |
| `lib/core/theme/app_theme.dart` | **Modify.** Real `ThemeData` + component themes. `AppSpacing` moves out. |
| `lib/main.dart` | **Modify.** Pin `themeMode: ThemeMode.light`, drop `darkTheme`. |
| `lib/core/widgets/primary_button.dart` | **Create.** `PrimaryButton`, `SecondaryButton`. |
| `lib/core/widgets/app_text_field.dart` | **Create.** `AppTextField` (form + search variants). |
| `lib/core/widgets/app_card.dart` | **Create.** `AppCard`. |
| `lib/core/widgets/pill.dart` | **Create.** `Pill` + `PillTone`. |
| `lib/core/widgets/app_filter_chip.dart` | **Create.** `AppFilterChip`. |
| `lib/core/widgets/section_header.dart` | **Create.** `SectionHeader`. |
| `lib/core/widgets/avatar.dart` | **Create.** `Avatar` + `AvatarSize`. |
| `lib/core/widgets/worker_card.dart` | **Create.** `WorkerCard`. |
| `lib/core/widgets/app_bottom_nav.dart` | **Create.** `AppBottomNav` + `AppBottomNavTab`. |
| `lib/features/dev/component_gallery_screen.dart` | **Create.** Visual-verification gallery (dev-only). |

`AppSpacing` currently lives in `app_theme.dart:4-12`. It moves to `app_spacing.dart` in Task 3.

---

### Task 1: Light-only semantic color tokens

Rewrites `app_colors.dart` and mechanically migrates all 272 call sites. This is a rename + delete only — no screen's layout changes.

**Files:**
- Modify: `lib/core/theme/app_colors.dart` (full rewrite)
- Modify: `lib/core/theme/app_theme.dart:20-32` (stop referencing deleted members)
- Modify: `lib/main.dart:19-21`
- Modify: ~17 screen files under `lib/features/` (mechanical identifier rename)
- Test: `test/core/theme/app_colors_test.dart` (create)
- Test: `test/core/theme/app_theme_test.dart` (rewrite)

**Interfaces:**
- Consumes: nothing.
- Produces: `AppColors` with these exact members, all `static const Color`:
  `teal`, `tealDark`, `green`, `greenDark`, `background`, `surface`, `surfaceSubtle`, `surfaceMuted`, `surfaceInk`, `textPrimary`, `textSecondary`, `textTertiary`, `textSlate`, `textDisabled`, `onPrimary`, `border`, `borderSubtle`, `successTint`, `tealTint`, `infoTint`, `warningTint`, `successSolid`, `whiteAlpha18`, `error`, `warningText`.

- [ ] **Step 1: Write the failing test**

Create `test/core/theme/app_colors_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_colors.dart';

void main() {
  group('AppColors', () {
    test('brand and surface tokens match the approved design', () {
      expect(AppColors.teal, const Color(0xFF0097A7));
      expect(AppColors.tealDark, const Color(0xFF00838F));
      expect(AppColors.green, const Color(0xFF22C55E));
      expect(AppColors.background, const Color(0xFFF5F7FA));
      expect(AppColors.surface, const Color(0xFFFFFFFF));
      expect(AppColors.surfaceInk, const Color(0xFF1A1A2E));
    });

    test('text tokens match the approved design', () {
      expect(AppColors.textPrimary, const Color(0xFF1A1A2E));
      expect(AppColors.textSecondary, const Color(0xFF6B7280));
      expect(AppColors.textTertiary, const Color(0xFF9AA3B2));
      expect(AppColors.textSlate, const Color(0xFF3A4254));
    });

    test('successTint is green at 12% alpha', () {
      expect(AppColors.successTint, const Color(0x1F22C55E));
    });
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/theme/app_colors_test.dart`
Expected: FAIL — compile errors, e.g. `The getter 'background' isn't defined for the type 'AppColors'`.

- [ ] **Step 3: Rewrite `app_colors.dart`**

Replace the entire file:

```dart
import 'package:flutter/material.dart';

/// Design tokens extracted from `Design/ServLocal App (standalone).html`,
/// scoped to the prototype's 41 phone frames so gallery chrome (the mockup
/// bezel and its captions) is excluded.
///
/// Light-only: the approved design defines no dark mode.
class AppColors {
  const AppColors._();

  // Brand
  static const teal = Color(0xFF0097A7);
  static const tealDark = Color(0xFF00838F);
  static const green = Color(0xFF22C55E);
  static const greenDark = Color(0xFF15803D);

  // Surfaces
  static const background = Color(0xFFF5F7FA);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceSubtle = Color(0xFFF8FAFC);
  static const surfaceMuted = Color(0xFFF0F2F5);
  static const surfaceInk = Color(0xFF1A1A2E);

  // Text
  static const textPrimary = Color(0xFF1A1A2E);
  static const textSecondary = Color(0xFF6B7280);
  static const textTertiary = Color(0xFF9AA3B2);
  static const textSlate = Color(0xFF3A4254);
  static const textDisabled = Color(0xFFC2C8D2);
  static const onPrimary = Color(0xFFFFFFFF);

  // Borders
  static const border = Color(0xFFE6EAF0);
  static const borderSubtle = Color(0xFFEEF1F5);

  // Tints
  static const successTint = Color(0x1F22C55E); // green @ 12%
  static const tealTint = Color(0x1A0097A7); // teal  @ 10%
  static const infoTint = Color(0xFFE8F0FF);
  static const warningTint = Color(0xFFFFF6DA);
  static const successSolid = Color(0xFFE5F7EC);
  static const whiteAlpha18 = Color(0x2EFFFFFF); // white @ 18%

  // Status
  static const error = Color(0xFFEF4444);
  static const warningText = Color(0xFFB45309);
}
```

Deleted: `tealDarkMode`, `errorDark`, `warning`, `warningDark`, `info`, `darkBackground`, `darkSurface`, `darkBorder`, `darkTextPrimary`, `darkTextSecondary`. (`warning`/`warningDark`/`info` had 0 usages; the rest were dark-mode only.)

- [ ] **Step 4: Migrate the 272 call sites**

These are pure identifier renames. Run from `mobile/`:

```bash
grep -rl "AppColors\.light" lib/ | xargs sed -i \
  -e 's/AppColors\.lightTextPrimary/AppColors.textPrimary/g' \
  -e 's/AppColors\.lightTextSecondary/AppColors.textSecondary/g' \
  -e 's/AppColors\.lightTextTertiary/AppColors.textTertiary/g' \
  -e 's/AppColors\.lightBackground/AppColors.background/g' \
  -e 's/AppColors\.lightSurface/AppColors.surface/g' \
  -e 's/AppColors\.lightBorder/AppColors.border/g'
```

Verify none remain:

```bash
grep -rn "AppColors\.light\|AppColors\.dark" lib/ || echo "clean"
```

Expected: `clean`

- [ ] **Step 5: Unbreak `app_theme.dart`**

`app_theme.dart:20-32` references deleted members. Replace the whole class body with a light-only stub — Task 4 builds the real theme. Keep the existing `AppSpacing` class at the top of the file untouched for now; Task 3 moves it.

```dart
class AppTheme {
  const AppTheme._();

  static ThemeData get light {
    const colorScheme = ColorScheme.light(
      primary: AppColors.teal,
      onPrimary: AppColors.onPrimary,
      secondary: AppColors.green,
      onSecondary: AppColors.onPrimary,
      error: AppColors.error,
      onError: AppColors.onPrimary,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: AppColors.background,
      dividerColor: AppColors.border,
    );
  }
}
```

Delete `static ThemeData get dark => _build(Brightness.dark);`, the `_build(Brightness)` signature, the `isDark` local, and the inaccurate comment blaming the platform font (fonts were never the cause — both are correctly bundled).

- [ ] **Step 6: Unbreak the two dependents of `AppTheme.dark`**

`lib/main.dart:19-21` and `test/core/theme/app_theme_test.dart:10` both reference `AppTheme.dark`.

In `lib/main.dart`, replace the `MaterialApp.router` theme arguments:

```dart
    return MaterialApp.router(
      title: 'ServLocal',
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      routerConfig: router,
    );
```

Replace `test/core/theme/app_theme_test.dart` entirely:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';

void main() {
  testWidgets('the light theme builds without throwing', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const SizedBox()),
    );

    expect(find.byType(SizedBox), findsOneWidget);
  });

  test('AppTheme exposes only a light theme', () {
    expect(AppTheme.light.brightness, Brightness.light);
  });
}
```

- [ ] **Step 7: Run the full suite and analyzer**

Run: `flutter test`
Expected: `All tests passed!` — **51 tests** (47 baseline, +3 from `app_colors_test.dart`, and `app_theme_test.dart` goes from 1 test to 2).

Run: `flutter analyze`
Expected: **18 issues**, all `withOpacity` infos. If the count rose, a rename broke something — fix before committing.

- [ ] **Step 8: Commit**

```bash
git add lib/core/theme/app_colors.dart lib/core/theme/app_theme.dart lib/main.dart test/core/theme/app_colors_test.dart test/core/theme/app_theme_test.dart lib/features/
git commit -m "feat(mobile): light-only semantic color tokens

Rename AppColors.light* to semantic names across 272 call sites and
delete the fabricated dark palette. Pin themeMode: ThemeMode.light in
main.dart, fixing the live bug where dark-mode users got a dark
scaffold with light-mode text.

The dark palette was scraped from the prototype's phone-bezel (#0B0B12,
present in zero screen surfaces) and gallery captions. The approved
design has no dark mode."
```

---

### Task 2: Typography scale

**Files:**
- Create: `lib/core/theme/app_typography.dart`
- Test: `test/core/theme/app_typography_test.dart`

**Interfaces:**
- Consumes: `AppColors` (Task 1).
- Produces: `AppTypography` with `static const TextStyle`: `displayLarge`, `displayMedium`, `titleLarge`, `titleMedium`, `bodyLarge`, `bodyMedium`, `labelSmall`.

Normalized per the approved deviation: 7 roles replace the design's 14 sizes. Rounding is nearest-step, ties up, so text is never made smaller than the design.

- [ ] **Step 1: Write the failing test**

Create `test/core/theme/app_typography_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_typography.dart';

void main() {
  group('AppTypography', () {
    test('display roles use Poppins at the normalized sizes', () {
      expect(AppTypography.displayLarge.fontFamily, 'Poppins');
      expect(AppTypography.displayLarge.fontSize, 26);
      expect(AppTypography.displayLarge.fontWeight, FontWeight.w700);

      expect(AppTypography.displayMedium.fontSize, 22);
      expect(AppTypography.titleLarge.fontSize, 18);
      expect(AppTypography.titleMedium.fontSize, 16);
    });

    test('body and label roles use Inter', () {
      expect(AppTypography.bodyLarge.fontFamily, 'Inter');
      expect(AppTypography.bodyLarge.fontSize, 16);
      expect(AppTypography.bodyMedium.fontSize, 14);
      expect(AppTypography.labelSmall.fontSize, 12);
    });

    test('no role is smaller than the 12px accessibility floor', () {
      final sizes = <double>[
        AppTypography.displayLarge.fontSize!,
        AppTypography.displayMedium.fontSize!,
        AppTypography.titleLarge.fontSize!,
        AppTypography.titleMedium.fontSize!,
        AppTypography.bodyLarge.fontSize!,
        AppTypography.bodyMedium.fontSize!,
        AppTypography.labelSmall.fontSize!,
      ];
      expect(sizes.every((s) => s >= 12), isTrue);
    });
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/theme/app_typography_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:mobile/core/theme/app_typography.dart'`.

- [ ] **Step 3: Create `app_typography.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';

/// The 7 normalized type roles.
///
/// The approved design uses 14 sizes including deliberate half-pixels
/// (12.5px x176, 13.5px x112). Normalizing to 7 roles is an approved
/// deviation: it trades pixel-fidelity for a consistent scale, and lifts the
/// design's 11px text (147 uses) to a 12px accessibility floor.
///
/// Rounding rule: nearest step, ties round up — never smaller than the design.
class AppTypography {
  const AppTypography._();

  static const _display = 'Poppins';
  static const _body = 'Inter';

  /// 24–26px in the design. Screen titles.
  static const displayLarge = TextStyle(
    fontFamily: _display,
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.2,
    letterSpacing: -0.5,
  );

  /// 20–22px in the design. Section titles, banner headings.
  static const displayMedium = TextStyle(
    fontFamily: _display,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.25,
    letterSpacing: -0.3,
  );

  /// 17–18px in the design. Card titles.
  static const titleLarge = TextStyle(
    fontFamily: _display,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.3,
  );

  /// 15–16px in the design, heading role.
  static const titleMedium = TextStyle(
    fontFamily: _display,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.35,
  );

  /// 15–16px in the design, prose role.
  static const bodyLarge = TextStyle(
    fontFamily: _body,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 1.5,
  );

  /// 13–14.5px in the design. Secondary copy.
  static const bodyMedium = TextStyle(
    fontFamily: _body,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.5,
  );

  /// 11–12.5px in the design. Badges, captions, overlines.
  static const labelSmall = TextStyle(
    fontFamily: _body,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.textSecondary,
    height: 1.35,
  );
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/theme/app_typography_test.dart`
Expected: PASS — 3 tests.

- [ ] **Step 5: Commit**

```bash
git add lib/core/theme/app_typography.dart test/core/theme/app_typography_test.dart
git commit -m "feat(mobile): add normalized 7-role typography scale"
```

---

### Task 3: Spacing, radius, and shadow tokens

**Files:**
- Create: `lib/core/theme/app_spacing.dart`
- Modify: `lib/core/theme/app_theme.dart:4-12` (remove the old `AppSpacing`)
- Test: `test/core/theme/app_spacing_test.dart`

**Interfaces:**
- Consumes: nothing (`AppShadows` uses raw `Color` literals for the shadow alphas).
- Produces:
  - `AppSpacing`: `xs`=4, `sm`=8, `md`=12, `lg`=16, `xl`=20, `xxl`=24, `xxxl`=32 (all `double`).
  - `AppRadius`: `sm`=6, `md`=12, `card`=14, `lg`=16, `pill`=99 (all `double`).
  - `AppShadows`: `card`, `cardAlt`, `tealGlow` (all `List<BoxShadow>`).

`AppSpacing` already exists at `app_theme.dart:4-12` with values 4/8/16/24/32. It moves here and gains `md`=12 and `xl`=20 to fit the 4pt grid. **Its existing `md` meant 16; here `md` means 12 and `lg` means 16.** Any pre-existing call site must be re-read, not assumed.

- [ ] **Step 1: Write the failing test**

Create `test/core/theme/app_spacing_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_spacing.dart';

void main() {
  test('AppSpacing is a 4pt grid', () {
    expect(AppSpacing.xs, 4);
    expect(AppSpacing.sm, 8);
    expect(AppSpacing.md, 12);
    expect(AppSpacing.lg, 16);
    expect(AppSpacing.xl, 20);
    expect(AppSpacing.xxl, 24);
    expect(AppSpacing.xxxl, 32);
  });

  test('AppRadius keeps the design literal values', () {
    expect(AppRadius.sm, 6);
    expect(AppRadius.md, 12);
    expect(AppRadius.card, 14);
    expect(AppRadius.lg, 16);
    expect(AppRadius.pill, 99);
  });

  test('AppShadows.card matches the design card shadow', () {
    final shadow = AppShadows.card.single;
    expect(shadow.blurRadius, 8);
    expect(shadow.offset.dy, 2);
  });

  test('AppShadows.tealGlow carries the design negative spread', () {
    final glow = AppShadows.tealGlow.single;
    expect(glow.blurRadius, 24);
    expect(glow.spreadRadius, -8);
    expect(glow.offset.dy, 10);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/theme/app_spacing_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:mobile/core/theme/app_spacing.dart'`.

- [ ] **Step 3: Create `app_spacing.dart`**

```dart
import 'package:flutter/material.dart';

/// 4pt grid. The design's real gaps are 4,5,6,8,9,10,11,12,13,14 — drifty in
/// the same way as its type scale. Normalized per the approved decision:
/// 5→4, 6→8, 9→8, 10→12, 11→12, 13→12, 14→16, 15→16.
class AppSpacing {
  const AppSpacing._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;
}

/// Kept at the design's literal values — radii are not drifty, and the 99px
/// pill is the design's signature. Note the primary CTA uses [card] (14), not
/// [pill]; the pill is for badges and chips.
class AppRadius {
  const AppRadius._();

  static const sm = 6.0;
  static const md = 12.0;
  static const card = 14.0;
  static const lg = 16.0;
  static const pill = 99.0;
}

/// Elevation tokens. The prototype's `rgba(11,11,18,0.45) 0 30px 60px -20px`
/// is deliberately absent: it occurs exactly 41 times — once per phone-mockup
/// frame — and is gallery chrome, not an app token.
class AppShadows {
  const AppShadows._();

  /// rgba(16,24,40,0.05) 0 2px 8px — the standard card shadow (40 uses).
  static const card = <BoxShadow>[
    BoxShadow(color: Color(0x0D101828), blurRadius: 8, offset: Offset(0, 2)),
  ];

  /// rgba(16,24,40,0.04) 0 2px 8px — a lighter variant (21 uses).
  static const cardAlt = <BoxShadow>[
    BoxShadow(color: Color(0x0A101828), blurRadius: 8, offset: Offset(0, 2)),
  ];

  /// rgba(0,151,167,0.55) 0 10px 24px -8px — the primary CTA glow.
  /// The CSS -8px spread maps to BoxShadow.spreadRadius.
  static const tealGlow = <BoxShadow>[
    BoxShadow(
      color: Color(0x8C0097A7),
      blurRadius: 24,
      spreadRadius: -8,
      offset: Offset(0, 10),
    ),
  ];
}
```

- [ ] **Step 4: Remove the old `AppSpacing` from `app_theme.dart`**

First find any call sites of the old values:

```bash
grep -rn "AppSpacing\." lib/ test/ || echo "no call sites"
```

If a call site uses the old `AppSpacing.md` (which meant 16), rewrite it to `AppSpacing.lg`. Then delete lines 4–12 of `lib/core/theme/app_theme.dart` (the old `AppSpacing` class) and add the import:

```dart
import 'package:mobile/core/theme/app_spacing.dart';
```

- [ ] **Step 5: Run the suite**

Run: `flutter test`
Expected: `All tests passed!` — **58 tests** (54 after Task 2, +4 from `app_spacing_test.dart`).

Run: `flutter analyze`
Expected: **18 issues** (unchanged baseline).

- [ ] **Step 6: Commit**

```bash
git add lib/core/theme/app_spacing.dart lib/core/theme/app_theme.dart test/core/theme/app_spacing_test.dart
git commit -m "feat(mobile): add spacing, radius, and shadow tokens"
```

---

### Task 4: Real ThemeData with component themes

**Files:**
- Modify: `lib/core/theme/app_theme.dart` (full rewrite)
- Test: `test/core/theme/app_theme_test.dart` (extend)

**Interfaces:**
- Consumes: `AppColors` (T1), `AppTypography` (T2), `AppSpacing`/`AppRadius` (T3).
- Produces: `AppTheme.light` → `ThemeData` with a populated `textTheme`, `elevatedButtonTheme`, `outlinedButtonTheme`, `inputDecorationTheme`, `cardTheme`, `appBarTheme`, `dividerTheme`. No `AppTheme.dark` exists.

- [ ] **Step 1: Write the failing test**

Replace `test/core/theme/app_theme_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/theme/app_typography.dart';

void main() {
  testWidgets('the light theme builds without throwing', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const SizedBox()),
    );

    expect(find.byType(SizedBox), findsOneWidget);
  });

  group('AppTheme.light', () {
    test('is light and uses Inter as the default family', () {
      expect(AppTheme.light.brightness, Brightness.light);
      expect(AppTheme.light.textTheme.bodyLarge?.fontFamily, 'Inter');
    });

    test('wires the typography scale into textTheme', () {
      final t = AppTheme.light.textTheme;
      expect(t.displayLarge?.fontSize, AppTypography.displayLarge.fontSize);
      expect(t.bodyMedium?.fontSize, AppTypography.bodyMedium.fontSize);
      expect(t.labelSmall?.fontSize, AppTypography.labelSmall.fontSize);
    });

    test('wires component themes so screens need no local styling', () {
      expect(AppTheme.light.elevatedButtonTheme.style, isNotNull);
      expect(AppTheme.light.outlinedButtonTheme.style, isNotNull);
      expect(AppTheme.light.inputDecorationTheme.filled, isTrue);
      expect(
        AppTheme.light.inputDecorationTheme.fillColor,
        AppColors.surfaceSubtle,
      );
      expect(AppTheme.light.scaffoldBackgroundColor, AppColors.background);
    });
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/theme/app_theme_test.dart`
Expected: FAIL — `Expected: <true> Actual: <null>` on `inputDecorationTheme.filled` (the Task 1 stub sets none of these).

- [ ] **Step 3: Rewrite `app_theme.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';

/// The app's single theme. The approved design defines no dark mode, so no
/// dark variant exists here — see the 2026-07-17 design-system spec.
class AppTheme {
  const AppTheme._();

  static ThemeData get light {
    const colorScheme = ColorScheme.light(
      primary: AppColors.teal,
      onPrimary: AppColors.onPrimary,
      secondary: AppColors.green,
      onSecondary: AppColors.onPrimary,
      error: AppColors.error,
      onError: AppColors.onPrimary,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: AppColors.background,
      dividerColor: AppColors.border,
      textTheme: const TextTheme(
        displayLarge: AppTypography.displayLarge,
        displayMedium: AppTypography.displayMedium,
        titleLarge: AppTypography.titleLarge,
        titleMedium: AppTypography.titleMedium,
        bodyLarge: AppTypography.bodyLarge,
        bodyMedium: AppTypography.bodyMedium,
        labelSmall: AppTypography.labelSmall,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.teal,
          foregroundColor: AppColors.onPrimary,
          disabledBackgroundColor: AppColors.textDisabled,
          disabledForegroundColor: AppColors.onPrimary,
          elevation: 0,
          minimumSize: const Size.fromHeight(56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          textStyle: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.teal,
          minimumSize: const Size.fromHeight(56),
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          textStyle: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceSubtle,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        hintStyle: AppTypography.bodyLarge.copyWith(
          color: AppColors.textTertiary,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.teal, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppTypography.titleLarge,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
```

> If the analyzer rejects `CardThemeData`, this Flutter version predates the
> rename — use `CardTheme` instead. Check with `flutter --version`.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/theme/app_theme_test.dart`
Expected: PASS — 4 tests.

- [ ] **Step 5: Run the full suite**

Run: `flutter test`
Expected: `All tests passed!` — **60 tests** (58 after Task 3; `app_theme_test.dart` goes from 2 tests to 4).

Run: `flutter analyze`
Expected: **18 issues** (unchanged).

- [ ] **Step 6: Commit**

```bash
git add lib/core/theme/app_theme.dart test/core/theme/app_theme_test.dart
git commit -m "feat(mobile): build real ThemeData with textTheme and component themes"
```

---

### Task 5: PrimaryButton and SecondaryButton

**Files:**
- Create: `lib/core/widgets/primary_button.dart`
- Test: `test/core/widgets/primary_button_test.dart`

**Interfaces:**
- Consumes: `AppColors`, `AppTypography`, `AppRadius`, `AppShadows`.
- Produces:
  - `enum PrimaryButtonSize { large, medium, small }` → heights 56 / 44 / 36.
  - `PrimaryButton({required String label, VoidCallback? onPressed, bool isLoading = false, PrimaryButtonSize size = PrimaryButtonSize.large})`
  - `SecondaryButton({required String label, VoidCallback? onPressed, PrimaryButtonSize size = PrimaryButtonSize.large})`

Measured from the prototype: the large CTA is height 55–57 (normalized 56), radius **14 (`AppRadius.card`, not pill)**, Poppins 16/700, shadow `tealGlow`. Medium: height 45→44, radius 12, Inter 14/700, no shadow. Small: height 36, radius 12, no shadow. `onPressed: null` disables. `isLoading` shows a spinner and blocks taps.

- [ ] **Step 1: Write the failing test**

Create `test/core/widgets/primary_button_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/primary_button.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  testWidgets('renders its label and fires onPressed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(
      PrimaryButton(label: 'Sign In', onPressed: () => taps++),
    ));

    expect(find.text('Sign In'), findsOneWidget);
    await tester.tap(find.byType(PrimaryButton));
    expect(taps, 1);
  });

  testWidgets('a null onPressed disables the button', (tester) async {
    await tester.pumpWidget(_host(
      const PrimaryButton(label: 'Sign In', onPressed: null),
    ));

    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(button.onPressed, isNull);
  });

  testWidgets('isLoading shows a spinner, hides the label, blocks taps',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(
      PrimaryButton(label: 'Sign In', isLoading: true, onPressed: () => taps++),
    ));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Sign In'), findsNothing);

    await tester.tap(find.byType(PrimaryButton));
    expect(taps, 0);
  });

  testWidgets('SecondaryButton renders and fires onPressed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(
      SecondaryButton(label: 'Cancel', onPressed: () => taps++),
    ));

    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.byType(SecondaryButton));
    expect(taps, 1);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/widgets/primary_button_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:mobile/core/widgets/primary_button.dart'`.

- [ ] **Step 3: Create `primary_button.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';

/// Measured from the approved prototype: large CTAs are 55–57px tall
/// (normalized to 56) with a 14px radius — NOT a pill. The 99px pill is for
/// badges and chips.
enum PrimaryButtonSize { large, medium, small }

extension PrimaryButtonSizeX on PrimaryButtonSize {
  double get height => switch (this) {
        PrimaryButtonSize.large => 56,
        PrimaryButtonSize.medium => 44,
        PrimaryButtonSize.small => 36,
      };

  double get radius => switch (this) {
        PrimaryButtonSize.large => AppRadius.card,
        PrimaryButtonSize.medium => AppRadius.md,
        PrimaryButtonSize.small => AppRadius.md,
      };

  TextStyle get textStyle => switch (this) {
        PrimaryButtonSize.large =>
          AppTypography.titleMedium.copyWith(fontWeight: FontWeight.w700),
        _ => AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.w700),
      };

  bool get hasGlow => this == PrimaryButtonSize.large;
}

/// The teal call-to-action.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.size = PrimaryButtonSize.large,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final PrimaryButtonSize size;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null && !isLoading;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size.radius),
        boxShadow: isEnabled && size.hasGlow ? AppShadows.tealGlow : null,
      ),
      child: ElevatedButton(
        onPressed: isEnabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.teal,
          foregroundColor: AppColors.onPrimary,
          disabledBackgroundColor: AppColors.textDisabled,
          disabledForegroundColor: AppColors.onPrimary,
          elevation: 0,
          minimumSize: Size.fromHeight(size.height),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(size.radius),
          ),
          textStyle: size.textStyle,
        ),
        child: isLoading
            ? SizedBox(
                height: size.height * 0.4,
                width: size.height * 0.4,
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor:
                      AlwaysStoppedAnimation<Color>(AppColors.onPrimary),
                ),
              )
            : Text(label),
      ),
    );
  }
}

/// The outlined counterpart to [PrimaryButton].
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.size = PrimaryButtonSize.large,
  });

  final String label;
  final VoidCallback? onPressed;
  final PrimaryButtonSize size;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.teal,
        minimumSize: Size.fromHeight(size.height),
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(size.radius),
        ),
        textStyle: size.textStyle,
      ),
      child: Text(label),
    );
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/widgets/primary_button_test.dart`
Expected: PASS — 4 tests.

- [ ] **Step 5: Commit**

```bash
git add lib/core/widgets/primary_button.dart test/core/widgets/primary_button_test.dart
git commit -m "feat(mobile): add PrimaryButton and SecondaryButton"
```

---

### Task 6: AppTextField

**Files:**
- Create: `lib/core/widgets/app_text_field.dart`
- Test: `test/core/widgets/app_text_field_test.dart`

**Interfaces:**
- Consumes: `AppColors`, `AppTypography`, `AppRadius`, `AppSpacing`.
- Produces:
  - `enum AppTextFieldVariant { form, search }`
  - `AppTextField({String? label, String? hint, IconData? icon, Widget? trailing, TextEditingController? controller, bool obscureText = false, String? errorText, AppTextFieldVariant variant = AppTextFieldVariant.form, ValueChanged<String>? onChanged, TextInputType? keyboardType})`

Measured: form fields are 47–51 tall (normalized 48), fill `#F8FAFC` (`surfaceSubtle`), radius 12 (`AppRadius.md`), 1px `#E6EAF0` (`border`), text 16. Search fields are radius 14 (`AppRadius.card`), fill `#F5F7FA` (`background`), border `#EEF1F5` (`borderSubtle`).

- [ ] **Step 1: Write the failing test**

Create `test/core/widgets/app_text_field_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/app_text_field.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  testWidgets('renders label and hint, and reports changes', (tester) async {
    String? seen;
    await tester.pumpWidget(_host(
      AppTextField(
        label: 'Email',
        hint: 'you@example.com',
        onChanged: (v) => seen = v,
      ),
    ));

    expect(find.text('Email'), findsOneWidget);
    expect(find.text('you@example.com'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'a@b.com');
    expect(seen, 'a@b.com');
  });

  testWidgets('obscureText hides input', (tester) async {
    await tester.pumpWidget(_host(
      const AppTextField(label: 'Password', obscureText: true),
    ));

    expect(
      tester.widget<TextField>(find.byType(TextField)).obscureText,
      isTrue,
    );
  });

  testWidgets('errorText surfaces the error', (tester) async {
    await tester.pumpWidget(_host(
      const AppTextField(label: 'Email', errorText: 'Invalid email'),
    ));

    expect(find.text('Invalid email'), findsOneWidget);
  });

  testWidgets('search variant renders without a label', (tester) async {
    await tester.pumpWidget(_host(
      const AppTextField(
        hint: 'Search categories...',
        icon: Icons.search_rounded,
        variant: AppTextFieldVariant.search,
      ),
    ));

    expect(find.text('Search categories...'), findsOneWidget);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/widgets/app_text_field_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:mobile/core/widgets/app_text_field.dart'`.

- [ ] **Step 3: Create `app_text_field.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';

/// Form fields and search fields differ in the design: the search field is
/// rounder (14 vs 12) and sits on the page background rather than a fill.
enum AppTextFieldVariant { form, search }

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.label,
    this.hint,
    this.icon,
    this.trailing,
    this.controller,
    this.obscureText = false,
    this.errorText,
    this.variant = AppTextFieldVariant.form,
    this.onChanged,
    this.keyboardType,
  });

  final String? label;
  final String? hint;
  final IconData? icon;
  final Widget? trailing;
  final TextEditingController? controller;
  final bool obscureText;
  final String? errorText;
  final AppTextFieldVariant variant;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final isSearch = variant == AppTextFieldVariant.search;
    final radius = isSearch ? AppRadius.card : AppRadius.md;
    final fill = isSearch ? AppColors.background : AppColors.surfaceSubtle;
    final borderColor = isSearch ? AppColors.borderSubtle : AppColors.border;

    OutlineInputBorder outline(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: color, width: width),
        );

    final field = TextField(
      controller: controller,
      obscureText: obscureText,
      onChanged: onChanged,
      keyboardType: keyboardType,
      style: AppTypography.bodyLarge,
      decoration: InputDecoration(
        hintText: hint,
        errorText: errorText,
        filled: true,
        fillColor: fill,
        prefixIcon: icon == null
            ? null
            : Icon(icon, size: 20, color: AppColors.textTertiary),
        suffixIcon: trailing,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        hintStyle:
            AppTypography.bodyLarge.copyWith(color: AppColors.textTertiary),
        border: outline(borderColor),
        enabledBorder: outline(borderColor),
        focusedBorder: outline(AppColors.teal, width: 1.5),
        errorBorder: outline(AppColors.error),
        focusedErrorBorder: outline(AppColors.error, width: 1.5),
      ),
    );

    if (label == null) return field;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label!,
          style: AppTypography.labelSmall.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        field,
      ],
    );
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/widgets/app_text_field_test.dart`
Expected: PASS — 4 tests.

- [ ] **Step 5: Commit**

```bash
git add lib/core/widgets/app_text_field.dart test/core/widgets/app_text_field_test.dart
git commit -m "feat(mobile): add AppTextField with form and search variants"
```

---

### Task 7: AppCard and Pill

**Files:**
- Create: `lib/core/widgets/app_card.dart`
- Create: `lib/core/widgets/pill.dart`
- Test: `test/core/widgets/app_card_test.dart`
- Test: `test/core/widgets/pill_test.dart`

**Interfaces:**
- Consumes: `AppColors`, `AppTypography`, `AppRadius`, `AppShadows`, `AppSpacing`.
- Produces:
  - `AppCard({required Widget child, EdgeInsetsGeometry? padding, VoidCallback? onTap})`
  - `enum PillTone { success, successSolid, teal, ink, onImage }`
  - `Pill({required String label, PillTone tone = PillTone.success})`

Measured pills: radius **99** (`AppRadius.pill`), height 20–26 (normalized ~24), font 10.5–12 → `labelSmall` (12) at w700, padding `4px 10px`. Tones seen: solid green `#22C55E` + white text; green tint `rgba(34,197,94,0.12)` + green text; white-18% on teal + white text.

- [ ] **Step 1: Write the failing tests**

Create `test/core/widgets/app_card_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/app_card.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  testWidgets('renders its child', (tester) async {
    await tester.pumpWidget(_host(const AppCard(child: Text('Hello'))));
    expect(find.text('Hello'), findsOneWidget);
  });

  testWidgets('onTap fires when provided', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(
      AppCard(onTap: () => taps++, child: const Text('Tap me')),
    ));

    await tester.tap(find.text('Tap me'));
    expect(taps, 1);
  });
}
```

Create `test/core/widgets/pill_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/pill.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  testWidgets('renders its label', (tester) async {
    await tester.pumpWidget(_host(const Pill(label: 'Verified')));
    expect(find.text('Verified'), findsOneWidget);
  });

  testWidgets('success tone uses the tinted background', (tester) async {
    await tester.pumpWidget(_host(const Pill(label: 'Verified')));

    final container = tester.widget<Container>(find.byType(Container));
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.successTint);
  });

  testWidgets('successSolid tone uses solid green', (tester) async {
    await tester.pumpWidget(_host(
      const Pill(label: 'BG Checked', tone: PillTone.successSolid),
    ));

    final container = tester.widget<Container>(find.byType(Container));
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.green);
  });
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/core/widgets/app_card_test.dart test/core/widgets/pill_test.dart`
Expected: FAIL — both URIs don't exist.

- [ ] **Step 3: Create `app_card.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';

/// The white surface used for every card in the app.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: padding ?? const EdgeInsets.all(AppSpacing.lg),
      child: child,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.card,
      ),
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(AppRadius.card),
                child: content,
              ),
            ),
    );
  }
}
```

- [ ] **Step 4: Create `pill.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';

/// Pill tones observed in the approved design.
enum PillTone {
  /// Green tint + green text — "Verified", "Available now".
  success,

  /// Solid green + white text — "BG Checked" on a photo.
  successSolid,

  /// Teal tint + teal text.
  teal,

  /// Dark ink + white text.
  ink,

  /// White at 18% + white text — used on the teal banner.
  onImage,
}

/// A small status badge. Radius 99 — the design's signature pill. Unlike
/// [PrimaryButton], which is 14.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, this.tone = PillTone.success});

  final String label;
  final PillTone tone;

  Color get _background => switch (tone) {
        PillTone.success => AppColors.successTint,
        PillTone.successSolid => AppColors.green,
        PillTone.teal => AppColors.tealTint,
        PillTone.ink => AppColors.surfaceInk,
        PillTone.onImage => AppColors.whiteAlpha18,
      };

  Color get _foreground => switch (tone) {
        PillTone.success => AppColors.green,
        PillTone.successSolid => AppColors.onPrimary,
        PillTone.teal => AppColors.teal,
        PillTone.ink => AppColors.onPrimary,
        PillTone.onImage => AppColors.onPrimary,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: AppTypography.labelSmall.copyWith(
          color: _foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
```

- [ ] **Step 5: Run tests to verify they pass**

Run: `flutter test test/core/widgets/app_card_test.dart test/core/widgets/pill_test.dart`
Expected: PASS — 5 tests.

- [ ] **Step 6: Commit**

```bash
git add lib/core/widgets/app_card.dart lib/core/widgets/pill.dart test/core/widgets/app_card_test.dart test/core/widgets/pill_test.dart
git commit -m "feat(mobile): add AppCard and Pill"
```

---

### Task 8: AppFilterChip and SectionHeader

**Files:**
- Create: `lib/core/widgets/app_filter_chip.dart`
- Create: `lib/core/widgets/section_header.dart`
- Test: `test/core/widgets/app_filter_chip_test.dart`
- Test: `test/core/widgets/section_header_test.dart`

**Interfaces:**
- Consumes: `AppColors`, `AppTypography`, `AppRadius`, `AppSpacing`.
- Produces:
  - `AppFilterChip({required String label, bool selected = false, VoidCallback? onTap})`
  - `SectionHeader({required String title, String? actionLabel, VoidCallback? onAction})`

`SectionHeader` renders the design's "Browse Categories / See all" row. `AppFilterChip` is the pill-shaped selectable used on Explore and the Job Board: unselected = `surface` fill + `border`; selected = `teal` fill + white text.

- [ ] **Step 1: Write the failing tests**

Create `test/core/widgets/app_filter_chip_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/app_filter_chip.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  testWidgets('renders its label and fires onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(
      AppFilterChip(label: 'Plumbing', onTap: () => taps++),
    ));

    expect(find.text('Plumbing'), findsOneWidget);
    await tester.tap(find.text('Plumbing'));
    expect(taps, 1);
  });

  testWidgets('selected uses the teal fill', (tester) async {
    await tester.pumpWidget(_host(
      const AppFilterChip(label: 'Plumbing', selected: true),
    ));

    final container = tester.widget<Container>(find.byType(Container));
    expect((container.decoration! as BoxDecoration).color, AppColors.teal);
  });

  testWidgets('unselected uses the surface fill', (tester) async {
    await tester.pumpWidget(_host(const AppFilterChip(label: 'Plumbing')));

    final container = tester.widget<Container>(find.byType(Container));
    expect((container.decoration! as BoxDecoration).color, AppColors.surface);
  });
}
```

Create `test/core/widgets/section_header_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/section_header.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  testWidgets('renders the title alone when no action is given',
      (tester) async {
    await tester.pumpWidget(_host(const SectionHeader(title: 'Categories')));

    expect(find.text('Categories'), findsOneWidget);
    expect(find.byType(TextButton), findsNothing);
  });

  testWidgets('renders the action and fires onAction', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(SectionHeader(
      title: 'Top Rated Near You',
      actionLabel: 'See all',
      onAction: () => taps++,
    )));

    expect(find.text('See all'), findsOneWidget);
    await tester.tap(find.text('See all'));
    expect(taps, 1);
  });
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/core/widgets/app_filter_chip_test.dart test/core/widgets/section_header_test.dart`
Expected: FAIL — both URIs don't exist.

- [ ] **Step 3: Create `app_filter_chip.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';

/// The pill-shaped selectable filter used on Explore and the Job Board.
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.teal : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: selected ? AppColors.teal : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.labelSmall.copyWith(
            color: selected ? AppColors.onPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Create `section_header.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_typography.dart';

/// The design's "Browse Categories … See all" row.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: AppTypography.titleLarge),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            child: Text(
              actionLabel!,
              style: AppTypography.labelSmall.copyWith(
                color: AppColors.teal,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}
```

- [ ] **Step 5: Run tests to verify they pass**

Run: `flutter test test/core/widgets/app_filter_chip_test.dart test/core/widgets/section_header_test.dart`
Expected: PASS — 5 tests.

- [ ] **Step 6: Commit**

```bash
git add lib/core/widgets/app_filter_chip.dart lib/core/widgets/section_header.dart test/core/widgets/app_filter_chip_test.dart test/core/widgets/section_header_test.dart
git commit -m "feat(mobile): add AppFilterChip and SectionHeader"
```

---

### Task 9: Avatar and WorkerCard

**Files:**
- Create: `lib/core/widgets/avatar.dart`
- Create: `lib/core/widgets/worker_card.dart`
- Test: `test/core/widgets/avatar_test.dart`
- Test: `test/core/widgets/worker_card_test.dart`

**Interfaces:**
- Consumes: `AppColors`, `AppTypography`, `AppSpacing`, `Pill` + `PillTone` (T7), `AppCard` (T7).
- Produces:
  - `enum AvatarSize { sm, md, lg }` → diameters 36 / 46 / 64.
  - `Avatar({required String initials, String? imageUrl, AvatarSize size = AvatarSize.md})`
  - `WorkerCard({required String name, required String trade, required String initials, String? imageUrl, double? rating, int? reviewCount, String? distance, String? price, bool isVerified = false, VoidCallback? onTap})`

Avatar diameters 36/46 come from the design's measured circles. `WorkerCard` is the app's most repeated unit — Home, Explore, Favourites, Job Offers.

- [ ] **Step 1: Write the failing tests**

Create `test/core/widgets/avatar_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/avatar.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: Center(child: child)));

void main() {
  testWidgets('renders initials when no image is given', (tester) async {
    await tester.pumpWidget(_host(const Avatar(initials: 'MJ')));
    expect(find.text('MJ'), findsOneWidget);
  });

  testWidgets('size controls the diameter', (tester) async {
    await tester.pumpWidget(_host(
      const Avatar(initials: 'MJ', size: AvatarSize.lg),
    ));

    final box = tester.getSize(find.byType(Avatar));
    expect(box.width, 64);
    expect(box.height, 64);
  });
}
```

Create `test/core/widgets/worker_card_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/worker_card.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  testWidgets('renders name, trade, rating, distance and price',
      (tester) async {
    await tester.pumpWidget(_host(const WorkerCard(
      name: 'Marcus Johnson',
      trade: 'Master Plumber',
      initials: 'MJ',
      rating: 4.9,
      reviewCount: 127,
      distance: '1.2 mi',
      price: r'$75 visit fee',
    )));

    expect(find.text('Marcus Johnson'), findsOneWidget);
    expect(find.text('Master Plumber'), findsOneWidget);
    expect(find.textContaining('4.9'), findsOneWidget);
    expect(find.textContaining('127'), findsOneWidget);
    expect(find.text('1.2 mi'), findsOneWidget);
    expect(find.text(r'$75 visit fee'), findsOneWidget);
  });

  testWidgets('isVerified shows the Verified pill', (tester) async {
    await tester.pumpWidget(_host(const WorkerCard(
      name: 'Marcus Johnson',
      trade: 'Master Plumber',
      initials: 'MJ',
      isVerified: true,
    )));

    expect(find.text('Verified'), findsOneWidget);
  });

  testWidgets('onTap fires', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(WorkerCard(
      name: 'Marcus Johnson',
      trade: 'Master Plumber',
      initials: 'MJ',
      onTap: () => taps++,
    )));

    await tester.tap(find.text('Marcus Johnson'));
    expect(taps, 1);
  });
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/core/widgets/avatar_test.dart test/core/widgets/worker_card_test.dart`
Expected: FAIL — both URIs don't exist.

- [ ] **Step 3: Create `avatar.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_typography.dart';

/// Diameters measured from the design's avatar circles.
enum AvatarSize { sm, md, lg }

extension AvatarSizeX on AvatarSize {
  double get diameter => switch (this) {
        AvatarSize.sm => 36,
        AvatarSize.md => 46,
        AvatarSize.lg => 64,
      };

  double get fontSize => switch (this) {
        AvatarSize.sm => 12,
        AvatarSize.md => 14,
        AvatarSize.lg => 20,
      };
}

/// A circular avatar showing an image, or initials as the fallback.
class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    required this.initials,
    this.imageUrl,
    this.size = AvatarSize.md,
  });

  final String initials;
  final String? imageUrl;
  final AvatarSize size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size.diameter,
      height: size.diameter,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.tealTint,
          shape: BoxShape.circle,
        ),
        child: ClipOval(
          child: imageUrl != null
              ? Image.network(
                  imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => _initials(),
                )
              : _initials(),
        ),
      ),
    );
  }

  Widget _initials() => Center(
        child: Text(
          initials,
          style: AppTypography.labelSmall.copyWith(
            color: AppColors.teal,
            fontSize: size.fontSize,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}
```

- [ ] **Step 4: Create `worker_card.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';
import 'package:mobile/core/widgets/app_card.dart';
import 'package:mobile/core/widgets/avatar.dart';
import 'package:mobile/core/widgets/pill.dart';

/// The app's most repeated unit — Home, Explore, Favourites, Job Offers.
class WorkerCard extends StatelessWidget {
  const WorkerCard({
    super.key,
    required this.name,
    required this.trade,
    required this.initials,
    this.imageUrl,
    this.rating,
    this.reviewCount,
    this.distance,
    this.price,
    this.isVerified = false,
    this.onTap,
  });

  final String name;
  final String trade;
  final String initials;
  final String? imageUrl;
  final double? rating;
  final int? reviewCount;
  final String? distance;
  final String? price;
  final bool isVerified;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Avatar(initials: initials, imageUrl: imageUrl),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: AppTypography.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isVerified) ...[
                      const SizedBox(width: AppSpacing.sm),
                      const Pill(label: 'Verified'),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(trade, style: AppTypography.bodyMedium),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (rating != null)
                      _Meta(
                        icon: Icons.star_rounded,
                        iconColor: AppColors.green,
                        label: reviewCount != null
                            ? '$rating ($reviewCount)'
                            : '$rating',
                      ),
                    if (distance != null)
                      _Meta(icon: Icons.place_outlined, label: distance!),
                  ],
                ),
              ],
            ),
          ),
          if (price != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(
              price!,
              style: AppTypography.labelSmall.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.label, this.iconColor});

  final IconData icon;
  final String label;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: iconColor ?? AppColors.textTertiary),
        const SizedBox(width: AppSpacing.xs),
        Text(label, style: AppTypography.labelSmall),
      ],
    );
  }
}
```

- [ ] **Step 5: Run tests to verify they pass**

Run: `flutter test test/core/widgets/avatar_test.dart test/core/widgets/worker_card_test.dart`
Expected: PASS — 5 tests.

- [ ] **Step 6: Commit**

```bash
git add lib/core/widgets/avatar.dart lib/core/widgets/worker_card.dart test/core/widgets/avatar_test.dart test/core/widgets/worker_card_test.dart
git commit -m "feat(mobile): add Avatar and WorkerCard"
```

---

### Task 10: AppBottomNav

**Files:**
- Create: `lib/core/widgets/app_bottom_nav.dart`
- Test: `test/core/widgets/app_bottom_nav_test.dart`

**Interfaces:**
- Consumes: `AppColors`, `AppTypography`, `AppSpacing`.
- Produces:
  - `enum AppBottomNavTab { home, explore, messages, account }`
  - `AppBottomNav({required AppBottomNavTab current, required ValueChanged<AppBottomNavTab> onSelect})`

The design's client tab bar: Home / Explore / Messages / Account. Selected = teal icon + teal label; unselected = `textTertiary`. This task only builds the widget — wiring it into `navigation_shells.dart` belongs to slices 3–5.

- [ ] **Step 1: Write the failing test**

Create `test/core/widgets/app_bottom_nav_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/app_bottom_nav.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(bottomNavigationBar: child));

void main() {
  testWidgets('renders all four tabs', (tester) async {
    await tester.pumpWidget(_host(AppBottomNav(
      current: AppBottomNavTab.home,
      onSelect: (_) {},
    )));

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
  });

  testWidgets('tapping a tab reports it', (tester) async {
    AppBottomNavTab? selected;
    await tester.pumpWidget(_host(AppBottomNav(
      current: AppBottomNavTab.home,
      onSelect: (t) => selected = t,
    )));

    await tester.tap(find.text('Explore'));
    expect(selected, AppBottomNavTab.explore);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/widgets/app_bottom_nav_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:mobile/core/widgets/app_bottom_nav.dart'`.

- [ ] **Step 3: Create `app_bottom_nav.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';

/// The client tab bar from the approved design.
enum AppBottomNavTab { home, explore, messages, account }

extension AppBottomNavTabX on AppBottomNavTab {
  String get label => switch (this) {
        AppBottomNavTab.home => 'Home',
        AppBottomNavTab.explore => 'Explore',
        AppBottomNavTab.messages => 'Messages',
        AppBottomNavTab.account => 'Account',
      };

  IconData get icon => switch (this) {
        AppBottomNavTab.home => Icons.home_rounded,
        AppBottomNavTab.explore => Icons.search_rounded,
        AppBottomNavTab.messages => Icons.chat_bubble_outline_rounded,
        AppBottomNavTab.account => Icons.person_outline_rounded,
      };
}

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.current,
    required this.onSelect,
  });

  final AppBottomNavTab current;
  final ValueChanged<AppBottomNavTab> onSelect;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.borderSubtle)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final tab in AppBottomNavTab.values)
                _NavItem(
                  tab: tab,
                  selected: tab == current,
                  onTap: () => onSelect(tab),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final AppBottomNavTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.teal : AppColors.textTertiary;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(tab.icon, size: 24, color: color),
            const SizedBox(height: AppSpacing.xs),
            Text(
              tab.label,
              style: AppTypography.labelSmall.copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/core/widgets/app_bottom_nav_test.dart`
Expected: PASS — 2 tests.

- [ ] **Step 5: Commit**

```bash
git add lib/core/widgets/app_bottom_nav.dart test/core/widgets/app_bottom_nav_test.dart
git commit -m "feat(mobile): add AppBottomNav"
```

---

### Task 11: Component gallery and visual verification

The slice is not done until the components are compared against the prototype in a browser. Code review cannot confirm visual fidelity.

**Files:**
- Create: `lib/features/dev/component_gallery_screen.dart`
- Modify: `lib/core/router/app_router.dart` (add a `/dev/gallery` route)

**Interfaces:**
- Consumes: every widget from Tasks 5–10.
- Produces: `ComponentGalleryScreen` at route `/dev/gallery`.

- [ ] **Step 1: Create the gallery screen**

```dart
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';
import 'package:mobile/core/widgets/app_bottom_nav.dart';
import 'package:mobile/core/widgets/app_card.dart';
import 'package:mobile/core/widgets/app_filter_chip.dart';
import 'package:mobile/core/widgets/app_text_field.dart';
import 'package:mobile/core/widgets/avatar.dart';
import 'package:mobile/core/widgets/pill.dart';
import 'package:mobile/core/widgets/primary_button.dart';
import 'package:mobile/core/widgets/section_header.dart';
import 'package:mobile/core/widgets/worker_card.dart';

/// Dev-only visual reference for comparing components against
/// `Design/ServLocal App (standalone).html` at 412px.
class ComponentGalleryScreen extends StatelessWidget {
  const ComponentGalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Component Gallery')),
      bottomNavigationBar: AppBottomNav(
        current: AppBottomNavTab.home,
        onSelect: (_) {},
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          Text('Typography', style: AppTypography.displayMedium),
          const SizedBox(height: AppSpacing.md),
          Text('displayLarge 26', style: AppTypography.displayLarge),
          Text('displayMedium 22', style: AppTypography.displayMedium),
          Text('titleLarge 18', style: AppTypography.titleLarge),
          Text('titleMedium 16', style: AppTypography.titleMedium),
          Text('bodyLarge 16', style: AppTypography.bodyLarge),
          Text('bodyMedium 14', style: AppTypography.bodyMedium),
          Text('labelSmall 12', style: AppTypography.labelSmall),
          const SizedBox(height: AppSpacing.xxl),

          const SectionHeader(title: 'Buttons', actionLabel: 'See all'),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(label: 'Sign In', onPressed: () {}),
          const SizedBox(height: AppSpacing.md),
          const PrimaryButton(label: 'Disabled', onPressed: null),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(label: 'Loading', isLoading: true, onPressed: () {}),
          const SizedBox(height: AppSpacing.md),
          SecondaryButton(label: 'Cancel', onPressed: () {}),
          const SizedBox(height: AppSpacing.xxl),

          Text('Pills', style: AppTypography.titleLarge),
          const SizedBox(height: AppSpacing.md),
          const Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              Pill(label: 'Verified'),
              Pill(label: 'BG Checked', tone: PillTone.successSolid),
              Pill(label: 'Zero Commission', tone: PillTone.teal),
              Pill(label: 'Ink', tone: PillTone.ink),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),

          Text('Chips', style: AppTypography.titleLarge),
          const SizedBox(height: AppSpacing.md),
          const Wrap(
            spacing: AppSpacing.sm,
            children: [
              AppFilterChip(label: 'Plumbing', selected: true),
              AppFilterChip(label: 'Electrical'),
              AppFilterChip(label: 'Cleaning'),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),

          Text('Fields', style: AppTypography.titleLarge),
          const SizedBox(height: AppSpacing.md),
          const AppTextField(
            label: 'Email',
            hint: 'you@example.com',
            icon: Icons.mail_outline_rounded,
          ),
          const SizedBox(height: AppSpacing.md),
          const AppTextField(
            hint: 'Find a plumber, electrician...',
            icon: Icons.search_rounded,
            variant: AppTextFieldVariant.search,
          ),
          const SizedBox(height: AppSpacing.md),
          const AppTextField(
            label: 'Email',
            hint: 'you@example.com',
            errorText: 'Invalid email',
          ),
          const SizedBox(height: AppSpacing.xxl),

          Text('Avatars', style: AppTypography.titleLarge),
          const SizedBox(height: AppSpacing.md),
          const Row(
            children: [
              Avatar(initials: 'MJ', size: AvatarSize.sm),
              SizedBox(width: AppSpacing.md),
              Avatar(initials: 'AW'),
              SizedBox(width: AppSpacing.md),
              Avatar(initials: 'SC', size: AvatarSize.lg),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),

          Text('Cards', style: AppTypography.titleLarge),
          const SizedBox(height: AppSpacing.md),
          const WorkerCard(
            name: 'Marcus Johnson',
            trade: 'Master Plumber',
            initials: 'MJ',
            rating: 4.9,
            reviewCount: 127,
            distance: '1.2 mi',
            price: r'$75 visit fee',
            isVerified: true,
          ),
          const SizedBox(height: AppSpacing.md),
          const AppCard(child: Text('A plain AppCard')),
          const SizedBox(height: AppSpacing.xxxl),
        ],
      ),
    );
  }
}
```

- [ ] **Step 2: Register the route**

Read `lib/core/router/app_router.dart` first — its `redirect` is auth-gated. Add the import:

```dart
import 'package:mobile/features/dev/component_gallery_screen.dart';
```

Add the route alongside the other top-level routes:

```dart
      GoRoute(
        path: '/dev/gallery',
        builder: (context, state) => const ComponentGalleryScreen(),
      ),
```

If `/dev/gallery` bounces to `/sign-in`, add it to whatever allow-list the redirect consults — match the existing pattern used for `/verify-phone` and `/location`.

- [ ] **Step 3: Run the full suite and analyzer**

Run: `flutter test`
Expected: `All tests passed!` — **85 tests**. The running total across this slice:

| After task | Tests | Added |
| --- | --- | --- |
| baseline | 47 | — |
| 1 | 51 | +3 colors, +1 theme |
| 2 | 54 | +3 typography |
| 3 | 58 | +4 spacing |
| 4 | 60 | +2 theme |
| 5 | 64 | +4 buttons |
| 6 | 68 | +4 text field |
| 7 | 73 | +2 card, +3 pill |
| 8 | 78 | +3 chip, +2 section header |
| 9 | 83 | +2 avatar, +3 worker card |
| 10 | 85 | +2 bottom nav |

Run: `flutter analyze`
Expected: **18 issues** — the unchanged baseline. Any new issue must be fixed now.

> If a total differs, count what was actually added rather than forcing the
> number to match — the point is that the 47 baseline tests still pass, not
> that a specific integer appears.

- [ ] **Step 4: Serve the approved prototype**

The launch config `design-app` already exists in `.claude/launch.json` and serves `Design/` on port 5500. Start it and open:

`http://localhost:5500/ServLocal%20App%20(standalone).html`

- [ ] **Step 5: Run the gallery in Chrome and compare**

Run: `flutter run -d chrome --web-port 5501`, then open `http://localhost:5501/#/dev/gallery`.

Compare against the prototype at 412px width. Tick each only after looking at it:

- [ ] Primary CTA: teal `#0097A7`, radius **14** (not a pill), height ~56, Poppins 16/700, visible teal glow beneath.
- [ ] Disabled CTA: grey `#C2C8D2` fill, no glow.
- [ ] Pills: fully rounded, ~24 tall; "Verified" is green-on-green-tint; "BG Checked" is white-on-solid-green.
- [ ] Form field: fill `#F8FAFC`, radius 12, 1px `#E6EAF0` border, ~48 tall.
- [ ] Search field: fill `#F5F7FA`, radius 14, border `#EEF1F5`.
- [ ] WorkerCard: white surface, radius 14, soft shadow; avatar 46; name/trade/rating/distance/price legible.
- [ ] Bottom nav: 4 tabs; selected teal, others `#9AA3B2`.
- [ ] Fonts: headings render in Poppins, body in Inter — **not** a fallback sans.

Fix any mismatch in the widget source (never in the gallery), re-run, re-check.

- [ ] **Step 6: Capture proof and commit**

Screenshot the gallery for the record, then:

```bash
git add lib/features/dev/component_gallery_screen.dart lib/core/router/app_router.dart
git commit -m "feat(mobile): add dev component gallery for visual verification"
```

---

## Definition of Done

- [ ] `grep -rn "AppColors\.light\|AppColors\.dark\|AppTheme\.dark" lib/ test/` returns nothing.
- [ ] `main.dart` pins `themeMode: ThemeMode.light`; the dark-mode bug cannot reproduce.
- [ ] `app_theme.dart` exposes a populated `textTheme` plus button, input, card, appBar, and divider themes.
- [ ] All 10 widgets exist under `lib/core/widgets/`, each with tests.
- [ ] `grep -rn "0xFF" lib/core/widgets/` returns nothing (tokens only).
- [ ] `flutter test` → all passing, no regression from the 47 baseline.
- [ ] `flutter analyze` → 18 issues, unchanged from baseline.
- [ ] Every checkbox in Task 11 Step 5 ticked against the real prototype.

## Notes For Slices 2–6

- The 18 `withOpacity` infos live in screen files. Fix them as each screen is refactored; the count should reach 0 by the end of slice 6.
- **`AppSpacing.md` changed meaning:** it was 16, it is now 12. Re-read every call site; never assume.
- Screens still import `dummy_data.dart`. Intentional until the API-wiring slice.
- `PrimaryButton` is radius 14. If a screen looks like it wants a pill-shaped button, re-measure the prototype before adding a variant — the pill is for badges and chips.
