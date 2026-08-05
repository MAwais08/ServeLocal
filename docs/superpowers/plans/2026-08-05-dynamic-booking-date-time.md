# Dynamic Booking Date & Time Selection Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Refactor `BookingTimeScreen` (`mobile/lib/screens/client/booking_time_screen.dart`) to render dynamic rolling dates starting from `DateTime.now()`, provide a calendar DatePicker modal, group time slots by period (Morning, Afternoon, Evening), and provide a Custom TimePicker modal.

**Architecture:** Modify `_BookingTimeScreenState` state to generate dynamic `List<DateTime>` initialized with `DateTime.now()` + 13 days, handle `showDatePicker`, group time slots into Morning/Afternoon/Evening, handle `showTimePicker`, and format selections into `BookingController`.

**Tech Stack:** Flutter, Dart, Intl / DateTime, Provider.

## Global Constraints
- Light mode only, no raw hex literals outside `SL` theme tokens.
- `flutter analyze` 0 errors.
- All `flutter test` passing cleanly.

---

### Task 1: Refactor `BookingTimeScreen` to Dynamic Dates & Time Slots

**Files:**
- Modify: `mobile/lib/screens/client/booking_time_screen.dart`
- Create/Modify: `mobile/test/screens/client/booking_time_screen_test.dart`

- [ ] **Step 1: Build dynamic date strip generator & DatePicker trigger in `BookingTimeScreen`**

Replace static May `_dates` with dynamic `List<DateTime> _availableDates` generated from `DateTime.now()` for 14 days. Add `_pickCustomDate()` method using `showDatePicker`.

- [ ] **Step 2: Build categorized time slots & Custom TimePicker trigger**

Group slots into Morning (`8:00 AM`, `9:30 AM`, `11:00 AM`), Afternoon (`12:30 PM`, `2:00 PM`, `3:30 PM`), and Evening (`5:00 PM`, `6:30 PM`). Add `_pickCustomTime()` method using `showTimePicker`.

- [ ] **Step 3: Add widget tests for `BookingTimeScreen`**

Create `mobile/test/screens/client/booking_time_screen_test.dart` verifying dynamic date selection, date picker, time slot selection, and custom time selection.

- [ ] **Step 4: Run `flutter analyze` and `flutter test`**

Run: `flutter analyze` and `flutter test`.

- [ ] **Step 5: Commit changes**

```bash
git add mobile/lib/screens/client/booking_time_screen.dart mobile/test/screens/client/booking_time_screen_test.dart
git commit -m "feat: refactor BookingTimeScreen with dynamic date strip, DatePicker, and Custom TimePicker"
```
