# Job Details Screen Polish & Form Validation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Polish `BookingDetailsScreen` (`mobile/lib/screens/client/booking_details_screen.dart`), adding robust validation for address (min 5 chars), issue title (min 3 chars), description (10-500 chars), photo count limits (max 3), 16:9 photo frames, and issue suggestion hint badges.

**Architecture:** Update `_BookingDetailsScreenState` in `booking_details_screen.dart`:
- Refactor address, issue, photo, and description cards.
- Add character counters and robust form validators.
- Update/add widget tests in `booking_details_screen_test.dart`.

**Tech Stack:** Flutter, Dart, Provider, SL Theme Tokens.

## Global Constraints
- Light mode only, no raw hex literals outside `SL` theme tokens.
- `flutter analyze` 0 errors.
- All `flutter test` passing cleanly.

---

### Task 1: Polish Job Details Screen & Add Form Validation

**Files:**
- Modify: `mobile/lib/screens/client/booking_details_screen.dart`
- Create/Modify: `mobile/test/screens/client/booking_details_screen_test.dart`

- [ ] **Step 1: Update Address & Issue Cards with validators & hint chips**

Update address validator (`minLength 5`), issue title validator (`minLength 3`), and style issue suggestions as hint pills (`💡 Hint: Tap to fill`).

- [ ] **Step 2: Update Photo & Description Cards with counters & limits**

Add `${_photos.length}/3 Photos` badge, 16:9 photo frames, max 3 photos cap, and description counter `${_descriptionCtl.text.length}/500 chars` with 10-500 chars validator.

- [ ] **Step 3: Add widget tests for `BookingDetailsScreen`**

Create `mobile/test/screens/client/booking_details_screen_test.dart` verifying form validation error states and quick fill hints.

- [ ] **Step 4: Run `flutter analyze` and `flutter test`**

Run: `flutter analyze` and `flutter test`.

- [ ] **Step 5: Commit changes**

```bash
git add mobile/lib/screens/client/booking_details_screen.dart mobile/test/screens/client/booking_details_screen_test.dart
git commit -m "feat: polish BookingDetailsScreen cards and add comprehensive form validation"
```
