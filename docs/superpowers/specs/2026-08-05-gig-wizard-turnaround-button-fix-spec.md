# Create/Edit Gig Wizard Button Label & Turnaround Guarantee Spec

## Overview
This design spec simplifies the bottom navigation button text to `"Next Step →"` across all wizard steps to eliminate text wrapping on mobile screens, and expands the Turnaround Guarantee status options from 3 to 5 choices.

---

## 1. Updates & Specs

### A. Next Button Label
- Steps 1, 2, and 3 primary action button: `"Next Step →"`.
- Step 4 (last step): `"Publish Service Gig"` (or `"Save Gig Changes"` when editing).

### B. Expanded Turnaround Guarantee Status Options
Expand `_turnarounds` list in `mobile/lib/screens/worker/create_gig_screen.dart` to 5 options:
1. `< 2 hrs`
2. `2 - 4 hrs`
3. `Same Day`
4. `1 - 2 Days`
5. `3 - 5 Days`

---

## 2. Files Modified
- `mobile/lib/screens/worker/create_gig_screen.dart` — updated `_turnarounds` list and `_buildBottomDock()` button label logic.
- `mobile/test/screens/worker/create_gig_screen_test.dart` — updated widget tests for `"Next Step →"` button tap.

---

## 3. Verification Plan
- Run `flutter analyze` — must return 0 errors.
- Run `flutter test` — all test suite must pass cleanly.
