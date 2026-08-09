# Professional Custom Date & Time Picker Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Refactor `BookingTimeScreen` (`mobile/lib/screens/client/booking_time_screen.dart`) to replace native dialogs with custom `SLModalBottomSheet` pickers for both Date and Time, add a 30-day scrollable date strip with `ScrollController`, and display a live Active Selection Summary card.

**Architecture:** Update `_BookingTimeScreenState` in `booking_time_screen.dart`:
- Replace native `showDatePicker` / `showTimePicker` with custom `_showCalendarModal` and `_showCustomTimeSheet`.
- Add `ScrollController` to date strip and auto-scroll when a date is picked.
- Render active selection summary card above `SLPrimaryButton`.

**Tech Stack:** Flutter, Dart, Provider, SL Theme Tokens.

## Global Constraints
- Light mode only, no raw hex literals outside `SL` theme tokens.
- `flutter analyze` 0 errors.
- All `flutter test` passing cleanly.

---

### Task 1: Build Custom Professional Date & Time Pickers in `BookingTimeScreen`

**Files:**
- Modify: `mobile/lib/screens/client/booking_time_screen.dart`
- Modify: `mobile/test/screens/client/booking_time_screen_test.dart`

- [ ] **Step 1: Implement custom `_showCalendarModal` bottom sheet**

Build a clean 30-day grid modal with month navigation (`< August 2026 >`), date tiles, and auto-scroll to selected index.

- [ ] **Step 2: Implement custom `_showCustomTimeSheet` bottom sheet**

Build a custom time picker bottom sheet with hour pills (1-12), minute pills (:00, :15, :30, :45), and AM/PM toggle pill.

- [ ] **Step 3: Add Active Selection Summary Card**

Add elevated mint surface card above CTA displaying active full date & time (e.g. `Wednesday, Aug 26, 2026 at 10:38 AM`).

- [ ] **Step 4: Update widget test suite**

Update `mobile/test/screens/client/booking_time_screen_test.dart` to verify new date & time modal interactions.

- [ ] **Step 5: Run `flutter analyze` and `flutter test`**

Run: `flutter analyze` and `flutter test`.

- [ ] **Step 6: Commit changes**

```bash
git add mobile/lib/screens/client/booking_time_screen.dart mobile/test/screens/client/booking_time_screen_test.dart
git commit -m "feat: replace native date/time pickers with custom SL modal sheets and add selection summary card"
```
