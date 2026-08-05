# Professional Custom Date & Time Picker Spec

## Overview
This design spec replaces native Flutter `showDatePicker` / `showTimePicker` dialogs in `BookingTimeScreen` (`mobile/lib/screens/client/booking_time_screen.dart`) with custom, bulletproof, highly responsive `SLModalBottomSheet` pickers and an expanded 30-day date strip with active selection summary banner.

---

## 1. Root Cause Resolution
- **Non-normalized BoxConstraints Error**: Native `showTimePicker` dial mode calculates unconstrained height bounds on Web and narrow viewports. Replacing native dialogs with a custom `SLModalBottomSheet` time selector eliminates all constraint assertions and font scale crashes.
- **Date Picker Selection Invisibility**: Picked dates were hidden off-screen when crossing month boundaries. Added `ScrollController` auto-scroll and explicit month/day card labels (`"Aug 26"`), plus a dynamic active selection summary card above the CTA.

---

## 2. Visual Architecture & Component Design

### A. Dynamic 30-Day Date Strip & Calendar Modal
- **Date Cards**: Displays day of week (`Wed`), day number (`26`), and month label (`Aug`) when dates cross into next month.
- **Active Month Header**: `[ < ] August 2026 [ > ]` with month navigation.
- **Calendar Modal (`_showCalendarModal`)**:
  - Clean 30-day grid modal displaying date tiles with today marker and active selection highlight.
  - Selecting a date immediately updates state, centers the date strip scroll position, and updates the summary.

### B. Categorized Time Slots & Custom Time Sheet
- **Categorized Slots Grid**:
  - 🌅 **Morning**: `8:00 AM`, `9:00 AM`, `10:00 AM`, `11:00 AM`
  - ☀️ **Afternoon**: `12:00 PM`, `1:00 PM`, `2:00 PM`, `3:00 PM`, `4:00 PM`
  - 🌙 **Evening**: `5:00 PM`, `6:00 PM`, `7:00 PM`, `8:00 PM`
- **Custom Time Sheet (`_showCustomTimeSheet`)**:
  - Gorgeous `SLModalBottomSheet` holding:
    - **Hour Selector**: 1 through 12 pill buttons.
    - **Minute Selector**: `:00`, `:15`, `:30`, `:45` pill buttons.
    - **Period Toggle**: `AM` | `PM` toggle.
    - `"Set Custom Time"` CTA button updating `_selectedTime` (e.g. `10:38 AM`).

### C. Active Selection Summary Card
- Elevated mint surface card (`#E0F2F1`) above CTA:
  - `"📅 Selected Schedule"`
  - `"Wednesday, August 26, 2026 at 10:38 AM"`

---

## 3. Files Modified
- `mobile/lib/screens/client/booking_time_screen.dart` — complete custom date & time picker refactor.
- `mobile/test/screens/client/booking_time_screen_test.dart` — updated widget tests.

---

## 4. Verification Plan
- `flutter analyze` — 0 errors.
- `flutter test` — all test suite passing.
