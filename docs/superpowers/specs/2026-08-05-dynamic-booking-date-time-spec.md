# Dynamic Booking Date & Time Selection Spec

## Overview
This design spec replaces the static hardcoded May dates in `BookingTimeScreen` (`mobile/lib/screens/client/booking_time_screen.dart`) with a dynamic rolling 14-day date strip starting from `DateTime.now()`, a native Calendar `showDatePicker` modal trigger, categorized time slots (Morning, Afternoon, Evening), and a `showTimePicker` custom time selector.

---

## 1. UX & Visual Architecture

### A. Dynamic Date Strip & Calendar Picker
- **Rolling Date Generator**: Generates 14 consecutive `DateTime` objects starting from `DateTime.now()`.
- **Date Strip Cards**:
  - Displays weekday abbrev (`Mon`, `Tue`, etc.), day number (`5`, `6`, etc.).
  - Special highlight badge for `Today`.
  - Active mint selection background (`SL.teal`), soft card shadow.
- **Header & Calendar Trigger**:
  - Row displaying active Month & Year (e.g., `"August 2026"`).
  - `"Pick Date 📅"` button triggering `showDatePicker(context: context, initialDate: selectedDate, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 90)))`.
  - Selecting a date outside the initial 14-day strip dynamically adds it to the date list and selects it.

### B. Categorized Time Slots & Custom Time Selection
- **Grouped Time Slots**:
  - 🌅 **Morning**: `8:00 AM`, `9:30 AM`, `11:00 AM`
  - ☀️ **Afternoon**: `12:30 PM`, `2:00 PM`, `3:30 PM`
  - 🌙 **Evening**: `5:00 PM`, `6:30 PM`
- **Custom Time Trigger**:
  - `"Custom Time 🕒"` button triggering `showTimePicker(context: context, initialTime: TimeOfDay.now())`.
  - Formats custom selected time (e.g., `4:15 PM`), stores in `_customTime`, and selects it.

### C. Booking Draft Storage
- Writes formatted `dateLabel` (e.g., `"Wednesday, Aug 5, 2026"`) and `timeLabel` (e.g., `"9:30 AM"`) to `BookingController` draft when `"Continue to Details →"` is tapped.

---

## 2. Files Modified
- `mobile/lib/screens/client/booking_time_screen.dart` — complete dynamic date & time selection refactor.
- `mobile/test/screens/client/booking_time_screen_test.dart` (or `widget_test.dart`) — widget tests for dynamic date and custom time picker.

---

## 3. Verification Plan
- `flutter analyze` — 0 errors.
- `flutter test` — all test suite passing.
