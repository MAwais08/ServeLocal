# Mobile Auth Screens Refactor — Design

**Date:** 2026-07-18
**Status:** Approved (pending user review)
**Slice:** 2 of 6 in the mobile screen-fidelity programme
**Scope:** `mobile/lib/features/auth/`, `mobile/lib/core/widgets/app_text_field.dart`, `mobile/test/core/widgets/app_text_field_test.dart`

## Problem

All 41 mobile screens are implemented, but they still contain inline styles and hex literals. Slices 2–6 are dedicated to refactoring these screens onto the Design System foundation established in Slice 1. 

Slice 2 focuses entirely on the **Auth feature flow** (8 routed screens). In this folder:
- There are **88 inline `TextStyle`** usages.
- There are **51 hardcoded `0xFF` hex colors** in layout code.
- There are **16 pre-existing `withOpacity` static analysis warnings** (out of the project-wide baseline of 18).
- The existing screens use raw `TextFormField` and custom validator configurations directly, which prevents clean drop-in of the current `AppTextField` widget because `AppTextField` wraps a plain `TextField` without form validation support.

## Approved Decisions

1. **Pure styling refactor:** Keep the layout, structure, and behavior exactly as they are currently implemented. Do not introduce new UI elements, flow changes, or wire up API features beyond what currently exists.
2. **Extend `AppTextField` as a prerequisite:** Modify the shared `AppTextField` to wrap `TextFormField` instead of `TextField`. Expose the parameters necessary for validation and advanced field features (`validator`, `autovalidateMode`, `maxLines`, `enabled`, `focusNode`, `textInputAction`, `onFieldSubmitted`) so it can be seamlessly used in forms.
3. **Keep behavior intact:** The 20 existing widget/unit tests for `auth/` must remain green. To ensure this, widget keys must be preserved and moved onto the new wrapper widgets where necessary.
4. **Target static analysis:** Drive the warning count from 18 to 2 by replacing all auth-screen occurrences of `withOpacity` with standard token colors or `Color.withValues(alpha: ...)`.

---

## 1. Prerequisite: Extend `AppTextField`

The `AppTextField` widget in [app_text_field.dart](file:///e:/Freelance/ServeLocal/mobile/lib/core/widgets/app_text_field.dart) must be refactored to support form validation.

### Changes
- Change internal `TextField` to `TextFormField`.
- Expose the following parameters (all optional and nullable, maintaining backward compatibility):
  - `FormFieldValidator<String>? validator`
  - `AutovalidateMode? autovalidateMode`
  - `int? maxLines = 1` (must default to `1` to match the default behavior of `TextField`)
  - `bool? enabled`
  - `FocusNode? focusNode`
  - `TextInputAction? textInputAction`
  - `ValueChanged<String>? onFieldSubmitted`
- Ensure the existing `AppTextField` tests in [app_text_field_test.dart](file:///e:/Freelance/ServeLocal/mobile/test/core/widgets/app_text_field_test.dart) are updated and pass.

---

## 2. Per-Screen Refactoring Specs

Below are the 8 screens sorted by complexity. For each screen, remove all inline `TextStyle` styles, inline `BoxDecoration` colors, border hexes, and replace raw buttons and inputs with their design system equivalents.

### 1. Welcome Screen
*File: [welcome_screen.dart](file:///e:/Freelance/ServeLocal/mobile/lib/features/auth/welcome_screen.dart)*
*Debt: 5 inline TextStyles, 0 hex literals, 4 `withOpacity` warnings*
- Replace custom `OutlinedButton` and `FilledButton` with `PrimaryButton` and `SecondaryButton`.
- Replace the inline `TextStyle` declarations on titles and text elements with `AppTypography` roles.
- Use `AppColors` for opacity or background tints where needed.

### 2. Forgot Password Screen
*File: [forgot_password_screen.dart](file:///e:/Freelance/ServeLocal/mobile/lib/features/auth/forgot_password_screen.dart)*
*Debt: 8 inline TextStyles, 3 hex literals, 0 `withOpacity` warnings*
- Replace raw `TextFormField` with `AppTextField`.
- Pass the validator callback to `AppTextField.validator`.
- Replace the custom buttons and typography inline styles with token-based equivalents.

### 3. Verify Phone Screen
*File: [verify_phone_screen.dart](file:///e:/Freelance/ServeLocal/mobile/lib/features/auth/verify_phone_screen.dart)*
*Debt: 8 inline TextStyles, 2 hex literals, 3 `withOpacity` warnings*
- Refactor styling of text, custom buttons, and the OTP container using design system typography and spacing.
- Keep the single-field OTP entry flow exactly as-is (do not alter layout to multi-digit boxes).

### 4. Location Screen
*File: [location_screen.dart](file:///e:/Freelance/ServeLocal/mobile/lib/features/auth/location_screen.dart)*
*Debt: 12 inline TextStyles, 7 hex literals, 2 `withOpacity` warnings*
- Replace text inputs with `AppTextField`.
- Refactor custom buttons and category tag chips.
- Clean up step indicators (Step 2 of 2) and skip buttons to use theme typography and spacing tokens.

### 5. Reset Password Screen
*File: [reset_password_screen.dart](file:///e:/Freelance/ServeLocal/mobile/lib/features/auth/reset_password_screen.dart)*
*Debt: 15 inline TextStyles, 13 hex literals, 3 `withOpacity` warnings*
- Replace the three password/code fields with `AppTextField`.
- Replace submit buttons and message banners using semantic token colors (`AppColors.successSolid`, `AppColors.greenDark`, etc.) instead of hardcoded hex values.

### 6. Create Account Screen
*File: [create_account_screen.dart](file:///e:/Freelance/ServeLocal/mobile/lib/features/auth/create_account_screen.dart)*
*Debt: 17 inline TextStyles, 14 hex literals, 0 `withOpacity` warnings*
- Replace input fields with `AppTextField` and validators.
- Apply step indicator styles.
- Style the terms/privacy checkbox with design tokens.
- Replace custom buttons.

### 7. Sign In Screen
*File: [sign_in_screen.dart](file:///e:/Freelance/ServeLocal/mobile/lib/features/auth/sign_in_screen.dart)*
*Debt: 18 inline TextStyles, 10 hex literals, 0 `withOpacity` warnings*
- Replace email and password `TextFormField`s with `AppTextField`. Move the widget Keys to `AppTextField` to keep the widget tests green.
- Replace standard buttons with `PrimaryButton` and `SecondaryButton`.
- Clean up social login buttons (Google and Apple) styling using design system colors and borders. (Since they are only used on this screen, they should remain inline but consume tokens).

### 8. Choose Location Screen
*File: [choose_location_screen.dart](file:///e:/Freelance/ServeLocal/mobile/lib/features/auth/choose_location_screen.dart)*
*Debt: 5 inline TextStyles, 2 hex literals, 4 `withOpacity` warnings*
- Refactor typography, buttons, and container styling using semantic color, typography, and spacing tokens.

---

## 3. Verification Plan

Every criterion is verified via commands or automated checks.

### Automated Checks
1. **Static Analysis:** `flutter analyze` must report exactly **2 issues** (representing the 2 pre-existing issues in `client_account_screens.dart`). The 16 issues in `auth/` must be completely eliminated.
2. **Widget/Unit Tests:** `flutter test` must report all **86 tests passing** (no regressions).
3. **Style Code Audits:**
   - `grep -c "TextStyle(" lib/features/auth/*.dart` must return `0`.
   - `grep -o "0xFF" lib/features/auth/*.dart` must return nothing/empty.
   - `grep -c "withOpacity" lib/features/auth/*.dart` must return `0`.

### Manual Checks
1. Boot the application on an emulator or visual device.
2. Verify that all 8 auth flow screens render correctly without layout issues.
3. Verify using the prototype at 412px that visual presentation matches the normalized design system typography and colors.
