# Mobile Auth Screens Refactor Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Refactor the 8 mobile auth flow screens to consume the design system tokens and widgets, eliminating all inline `TextStyle` and hex color declarations, and reducing static analysis issues to the minimum project baseline.

**Architecture:** 
- Shared inputs: Modify `AppTextField` to wrap `TextFormField` and expose validator and form-field parameters.
- Screen files: Update 8 auth screen files in `mobile/lib/features/auth/` to use `PrimaryButton`, `SecondaryButton`, `AppTextField`, and `AppTypography` roles.
- Tests: Maintain the 86-passing baseline in the widget test suite. Keys are preserved to prevent breaking existing assertions.

**Spec:** `docs/superpowers/specs/2026-07-18-mobile-auth-refactor-design.md`

## Global Constraints

- **Working directory is `mobile/`.** Every `flutter` command runs there.
- **Light mode only.** Keep pinning `themeMode: ThemeMode.light`.
- **UI-only.** Do not touch `backend/` or `lib/core/api/dummy_data.dart`.
- **Maintain key-based test lookups.** Ensure that Keys present on current inputs and buttons are preserved on the replacement widgets.
- **Baselines (must not regress):**
  - `flutter test` → **86 tests passing**.
  - `flutter analyze` → **2 issues** remaining after refactoring auth (down from the 18 pre-existing warnings in the project).
- **Tokens only.** Auth screens must contain zero `TextStyle` and hex literals (`0xFF...`) after this slice.
- **`withOpacity` is deprecated.** Use `Color.withValues(alpha: ...)` or design-system tint tokens.
- **Commit after every task.** Do not batch commits.

## File Structure

| File | Responsibility |
| --- | --- |
| `lib/core/widgets/app_text_field.dart` | **Modify.** Change wrapper to `TextFormField` and expose validator & other standard properties. |
| `test/core/widgets/app_text_field_test.dart` | **Modify.** Add tests for `AppTextField` validation. |
| `lib/features/auth/welcome_screen.dart` | **Modify.** Refactor styling and replace buttons. |
| `lib/features/auth/forgot_password_screen.dart` | **Modify.** Replace input and buttons. |
| `lib/features/auth/verify_phone_screen.dart` | **Modify.** Replace buttons and style text. |
| `lib/features/auth/location_screen.dart` | **Modify.** Replace input, chips, and style text. |
| `lib/features/auth/reset_password_screen.dart` | **Modify.** Replace fields, buttons, and status banners. |
| `lib/features/auth/create_account_screen.dart` | **Modify.** Replace fields, buttons, checkboxes, and styling. |
| `lib/features/auth/sign_in_screen.dart` | **Modify.** Replace fields, buttons, and social buttons. |
| `lib/features/auth/choose_location_screen.dart` | **Modify.** Refactor placeholders and styling. |

---

### Task 1: Extend `AppTextField` and Verify Compatibility

Modify `AppTextField` to wrap `TextFormField` and expose validation parameters. Ensure backward compatibility with existing tests.

**Files:**
- Modify: `lib/core/widgets/app_text_field.dart`
- Modify: `test/core/widgets/app_text_field_test.dart`

**Interfaces:**
- Add optional nullable parameters to `AppTextField` constructor:
  - `FormFieldValidator<String>? validator`
  - `AutovalidateMode? autovalidateMode`
  - `int? maxLines = 1`
  - `bool? enabled`
  - `FocusNode? focusNode`
  - `TextInputAction? textInputAction`
  - `ValueChanged<String>? onFieldSubmitted`

- [ ] **Step 1: Write the validation tests in `test/core/widgets/app_text_field_test.dart`**
  - Verify that validator behaves correctly when form is validated.
  - Verify that passing `maxLines` customizes the line count.
- [ ] **Step 2: Update `lib/core/widgets/app_text_field.dart`**
  - Switch `TextField` to `TextFormField` and wire up the new parameters.
- [ ] **Step 3: Verify tests pass**
  - Run `flutter test` and check that all 86 tests (including `app_text_field_test.dart` and existing auth tests) are green.
- [ ] **Step 4: Commit**
  - Commit message: `feat(mobile): extend AppTextField to wrap TextFormField and support validation`

---

### Task 2: Refactor Welcome Screen

Refactor Welcome Screen typography and buttons onto the design system.

**Files:**
- Modify: `lib/features/auth/welcome_screen.dart`

- [ ] **Step 1: Replace raw widgets and inline styles**
  - Replace raw buttons with `PrimaryButton` and `SecondaryButton`.
  - Replace inline `TextStyle` declarations with `AppTypography` roles (`displayLarge`, `bodyMedium`, etc.).
  - Replace `withOpacity` usages with `Color.withValues(alpha: ...)` or appropriate tokens.
- [ ] **Step 2: Run verification**
  - Run `flutter test` and check that the 86 tests are green.
  - Verify visually using the visual design app.
- [ ] **Step 3: Commit**
  - Commit message: `refactor(mobile): refactor welcome screen onto design system`

---

### Task 3: Refactor Forgot Password Screen

Refactor Forgot Password Screen onto the design system.

**Files:**
- Modify: `lib/features/auth/forgot_password_screen.dart`

- [ ] **Step 1: Replace widgets and inline styles**
  - Replace raw `TextFormField` with `AppTextField` and wire the validator.
  - Replace the reset submit button with `PrimaryButton`.
  - Replace back button / header styling with `AppTypography` and standard colors.
- [ ] **Step 2: Run verification**
  - Run `flutter test`.
- [ ] **Step 3: Commit**
  - Commit message: `refactor(mobile): refactor forgot password screen onto design system`

---

### Task 4: Refactor Verify Phone Screen

Refactor Verify Phone Screen onto the design system.

**Files:**
- Modify: `lib/features/auth/verify_phone_screen.dart`

- [ ] **Step 1: Replace widgets and inline styles**
  - Refactor text and custom button style.
  - Keep the single-field OTP entry flow layout as-is.
  - Remove all inline `TextStyle` and hex definitions.
- [ ] **Step 2: Run verification**
  - Run `flutter test`.
- [ ] **Step 3: Commit**
  - Commit message: `refactor(mobile): refactor verify phone screen onto design system`

---

### Task 5: Refactor Location Screen

Refactor Location Screen onto the design system.

**Files:**
- Modify: `lib/features/auth/location_screen.dart`

- [ ] **Step 1: Replace widgets and inline styles**
  - Replace location input field with `AppTextField`.
  - Refactor chips, tags, visual steps indicator, and skip options.
  - Remove hex color literals and direct `TextStyle` constructions.
- [ ] **Step 2: Run verification**
  - Run `flutter test`.
- [ ] **Step 3: Commit**
  - Commit message: `refactor(mobile): refactor location screen onto design system`

---

### Task 6: Refactor Reset Password Screen

Refactor Reset Password Screen onto the design system.

**Files:**
- Modify: `lib/features/auth/reset_password_screen.dart`

- [ ] **Step 1: Replace widgets and inline styles**
  - Replace code and password input fields with `AppTextField`.
  - Replace buttons.
  - Refactor the success banner background and text to use semantic token colors.
- [ ] **Step 2: Run verification**
  - Run `flutter test`.
- [ ] **Step 3: Commit**
  - Commit message: `refactor(mobile): refactor reset password screen onto design system`

---

### Task 7: Refactor Create Account Screen

Refactor Create Account Screen onto the design system.

**Files:**
- Modify: `lib/features/auth/create_account_screen.dart`

- [ ] **Step 1: Replace widgets and inline styles**
  - Replace Name, Email, Phone, and Password text fields with `AppTextField` and validators.
  - Replace step indicators and terms checkmark boxes with design system typography and spacing.
  - Replace continue and sign-in buttons with `PrimaryButton` and `SecondaryButton` or links.
- [ ] **Step 2: Run verification**
  - Run `flutter test`.
- [ ] **Step 3: Commit**
  - Commit message: `refactor(mobile): refactor create account screen onto design system`

---

### Task 8: Refactor Sign In Screen

Refactor Sign In Screen onto the design system.

**Files:**
- Modify: `lib/features/auth/sign_in_screen.dart`

- [ ] **Step 1: Replace widgets and inline styles**
  - Replace email and password fields with `AppTextField` and validators, ensuring that `Key('sign_in_email_field')` and `Key('sign_in_password_field')` are moved to the wrapping `AppTextField`.
  - Replace sign in button with `PrimaryButton` (preserving `Key('sign_in_submit_button')`).
  - Style Google and Apple social buttons using token colors, borders, and margins (no custom hexes).
  - Clean up remaining text styles and spacing.
- [ ] **Step 2: Run verification**
  - Run `flutter test` and confirm all 20 auth widget tests are green.
- [ ] **Step 3: Commit**
  - Commit message: `refactor(mobile): refactor sign in screen onto design system`

---

### Task 9: Refactor Choose Location Screen

Refactor Choose Location Screen onto the design system.

**Files:**
- Modify: `lib/features/auth/choose_location_screen.dart`

- [ ] **Step 1: Replace widgets and inline styles**
  - Replace typography, back button, and map mock container with design system tokens and standard widgets.
- [ ] **Step 2: Run verification**
  - Run `flutter test`.
- [ ] **Step 3: Commit**
  - Commit message: `refactor(mobile): refactor choose location screen onto design system`

---

### Task 10: Final Verification & Clean Up

Perform a final project-wide audit to guarantee compliance with the design spec success criteria.

- [ ] **Step 1: Check analysis**
  - Run `flutter analyze` and verify exactly 2 issues remain project-wide (both inside `client_account_screens.dart`).
- [ ] **Step 2: Run tests**
  - Run `flutter test` and check that all 86 tests pass.
- [ ] **Step 3: Audit style debt via grep**
  - Run `grep -c "TextStyle(" lib/features/auth/*.dart` (should be 0).
  - Run `grep -o "0xFF" lib/features/auth/*.dart` (should be empty).
  - Run `grep -c "withOpacity" lib/features/auth/*.dart` (should be 0).
- [ ] **Step 4: Commit**
  - Commit message: `refactor(mobile): complete auth screens refactor, zero styling debt`
