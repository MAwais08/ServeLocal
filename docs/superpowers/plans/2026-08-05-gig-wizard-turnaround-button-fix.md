# Create/Edit Gig Wizard Button Label & Turnaround Fix Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Update `CreateGigScreen` bottom dock button label to `"Next Step →"` across all steps, and expand turnaround options to 5 choices (`< 2 hrs`, `2 - 4 hrs`, `Same Day`, `1 - 2 Days`, `3 - 5 Days`).

**Architecture:** Modify `_turnarounds` in `create_gig_screen.dart` and update `_buildBottomDock()` primary button text logic to return `'Next Step →'`. Update widget tests in `create_gig_screen_test.dart`.

**Tech Stack:** Flutter, Dart, Provider.

## Global Constraints
- Light mode only, no raw hex literals.
- `flutter analyze` 0 errors.
- All `flutter test` passing.

---

### Task 1: Update Next Button Label & Turnaround Options in `CreateGigScreen`

**Files:**
- Modify: `mobile/lib/screens/worker/create_gig_screen.dart`
- Modify: `mobile/test/screens/worker/create_gig_screen_test.dart`

- [ ] **Step 1: Expand `_turnarounds` list in `create_gig_screen.dart`**

Update `static const List<String> _turnarounds = ['< 2 hrs', '2 - 4 hrs', 'Same Day', '1 - 2 Days', '3 - 5 Days'];`.

- [ ] **Step 2: Update `_buildBottomDock()` button label**

Update primary button label logic so that when `!isLastStep`, it displays `'Next Step →'`.

- [ ] **Step 3: Update widget tests in `create_gig_screen_test.dart`**

Update widget tests to tap `'Next Step →'` instead of `'Next: ... →'`.

- [ ] **Step 4: Run `flutter analyze` and `flutter test`**

Run: `flutter analyze` and `flutter test`.

- [ ] **Step 5: Commit changes**

```bash
git add mobile/lib/screens/worker/create_gig_screen.dart mobile/test/screens/worker/create_gig_screen_test.dart
git commit -m "feat: simplify wizard button label to Next Step -> and expand turnaround options to 5 choices"
```
