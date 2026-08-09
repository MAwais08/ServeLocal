# Step 2 Pricing & Turnaround Polish Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Update Step 2 (`_buildStep2()`) in `CreateGigScreen` to render turnaround guarantee options as a comfortable horizontal scrollable chip bar with icons, and add a dynamic smart guidance banner that updates based on selection.

**Architecture:** Modify `_buildStep2()` in `create_gig_screen.dart` to use `SingleChildScrollView(scrollDirection: Axis.horizontal)` for turnaround chips, map turnaround strings to icons, and compute dynamic guidance banner title/message.

**Tech Stack:** Flutter, Dart, Provider.

## Global Constraints
- Light mode only, no raw hex literals.
- `flutter analyze` 0 errors.
- All `flutter test` passing.

---

### Task 1: Polish Step 2 Turnaround Chips & Dynamic Banner

**Files:**
- Modify: `mobile/lib/screens/worker/create_gig_screen.dart`
- Modify: `mobile/test/screens/worker/create_gig_screen_test.dart`

- [ ] **Step 1: Update turnaround selector in `_buildStep2()`**

Replace squeezed `Row` with `SingleChildScrollView` containing horizontal chips with icons (`Icons.bolt_rounded`, `Icons.timer_outlined`, `Icons.today_rounded`, `Icons.calendar_today_rounded`, `Icons.date_range_rounded`).

- [ ] **Step 2: Add dynamic guidance banner logic to `_buildStep2()`**

Update `_buildProTipBanner` call in `_buildStep2()` to dynamically return title & message depending on `_turnaround`.

- [ ] **Step 3: Update widget test suite**

Run `flutter test test/screens/worker/create_gig_screen_test.dart` and update tests for step 2 turnaround selection.

- [ ] **Step 4: Run `flutter analyze` and `flutter test`**

Run: `flutter analyze` and `flutter test`.

- [ ] **Step 5: Commit changes**

```bash
git add mobile/lib/screens/worker/create_gig_screen.dart mobile/test/screens/worker/create_gig_screen_test.dart
git commit -m "feat: polish Step 2 turnaround chips with icons and dynamic smart guidance banner"
```
