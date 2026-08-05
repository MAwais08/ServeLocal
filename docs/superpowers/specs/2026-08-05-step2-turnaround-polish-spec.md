# Step 2 Pricing & Turnaround Polish Spec

## Overview
This design spec polishes **Step 2 (Pricing & Turnaround)** on `CreateGigScreen` (`mobile/lib/screens/worker/create_gig_screen.dart`), replacing cramped squeezed turnaround boxes with a comfortable horizontal scrollable chip bar with icons, and adding dynamic guidance banners.

---

## 1. UX & Visual Architecture

### A. Turnaround Guarantee Chips Bar
- **Layout**: `SingleChildScrollView(scrollDirection: Axis.horizontal)` with horizontal item spacing (8px).
- **Icons & Options**:
  - `< 2 hrs`: `Icons.bolt_rounded`
  - `2 - 4 hrs`: `Icons.timer_outlined`
  - `Same Day`: `Icons.today_rounded`
  - `1 - 2 Days`: `Icons.calendar_today_rounded`
  - `3 - 5 Days`: `Icons.date_range_rounded`
- **Styling**:
  - Active: `#E0F2F1` background, 1.6px `SL.teal` border, bold `SL.tealDeep` Sora font & icon.
  - Inactive: `SL.bgSubtle` background, `SL.border`, `SL.body` font.

### B. Dynamic Guidance Banner
- **Fast Turnaround (`< 2 hrs`, `2 - 4 hrs`)**:
  - Icon: `Icons.bolt_rounded`
  - Title: `"Speed Badge Advantage"`
  - Message: `"Gigs with fast turnaround are highlighted with an active badge in client search results."`
- **Same Day Service (`Same Day`)**:
  - Icon: `Icons.today_rounded`
  - Title: `"Same Day Service"`
  - Message: `"Same day delivery is ideal for urgent repair requests and standard diagnostic inspections."`
- **Project Service (`1 - 2 Days`, `3 - 5 Days`)**:
  - Icon: `Icons.date_range_rounded`
  - Title: `"Project Turnaround"`
  - Message: `"Multi-day turnaround gives you adequate time for custom labor, parts sourcing, and quality checks."`

---

## 2. Files Modified
- `mobile/lib/screens/worker/create_gig_screen.dart` — step 2 turnaround chips & dynamic guidance banner update.
- `mobile/test/screens/worker/create_gig_screen_test.dart` — updated widget tests for step 2 turnaround selection.

---

## 3. Verification Plan
- Run `flutter analyze` — 0 errors.
- Run `flutter test` — all test suite passing.
