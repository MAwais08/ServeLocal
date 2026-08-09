# Booking Confirm Screen Redesign Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redesign `BookingConfirmScreen` (`mobile/lib/screens/client/booking_confirm_screen.dart`), upgrading the worker profile summary card, booking overview section with edit links, zero-commission pricing breakdown, and cash payment guarantee banner.

**Architecture:** Update `_BookingConfirmScreenState` in `booking_confirm_screen.dart`:
- Refactor worker hero card, booking overview card, and pricing summary container.
- Create/update widget tests in `booking_confirm_screen_test.dart`.

**Tech Stack:** Flutter, Dart, Provider, SL Theme Tokens.

## Global Constraints
- Light mode only, no raw hex literals outside `SL` theme tokens.
- `flutter analyze` 0 errors.
- All `flutter test` passing cleanly.

---

### Task 1: Redesign Booking Confirm Screen & Update Tests

**Files:**
- Modify: `mobile/lib/screens/client/booking_confirm_screen.dart`
- Create/Modify: `mobile/test/screens/client/booking_confirm_screen_test.dart`

- [ ] **Step 1: Implement Rich Worker Hero Card & Booking Overview Section**

Add verified pro badge, speed badge, edit navigation link, and icon-based booking details grid.

- [ ] **Step 2: Implement Pricing Breakdown & Cash Payment Banner**

Add zero-commission badge, estimated total box, cash payment guarantee banner, and primary CTA subtext.

- [ ] **Step 3: Create/update widget tests for `BookingConfirmScreen`**

Create `mobile/test/screens/client/booking_confirm_screen_test.dart` verifying summary elements and booking submission flow.

- [ ] **Step 4: Run `flutter analyze` and `flutter test`**

Run: `flutter analyze` and `flutter test`.

- [ ] **Step 5: Commit changes**

```bash
git add mobile/lib/screens/client/booking_confirm_screen.dart mobile/test/screens/client/booking_confirm_screen_test.dart
git commit -m "feat: redesign BookingConfirmScreen with rich worker hero card, booking overview grid, and zero-commission summary"
```
