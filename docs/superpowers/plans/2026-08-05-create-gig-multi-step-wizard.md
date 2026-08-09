# Create/Edit Service Gig Multi-Step Wizard Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Refactor `CreateGigScreen` into a clean, focused 4-step wizard with a top animated progress bar, single step view focus per page, per-step validation gates, and a fixed bottom navigation dock (`Back` & `Next` / `Publish`).

**Architecture:** Maintain `_CreateGigScreenState` state values while adding `_currentStep` (0 to 3). Replace long single scroll view with a step switcher rendering Step 1 (Category & Title), Step 2 (Pricing & Turnaround), Step 3 (Description & Checklist), or Step 4 (Photos & Portfolio). Add top 4-segment progress bar and bottom navigation bar.

**Tech Stack:** Flutter, Dart, Provider, SL theme tokens (`lib/core/theme/`).

## Global Constraints

- **Light mode only**: Styling must use existing tokens in `lib/core/theme/` and `app_colors.dart`.
- **No raw hex literals**: Use `SL` theme tokens.
- **Verification baseline**: `flutter analyze` must stay at baseline (2 deprecation info issues in `client_account_screens.dart`, 0 errors).
- **Test Suite**: All existing `flutter test` cases must pass.

---

### Task 1: Add Step State, Header Progress Bar & Step Navigation Logic

**Files:**
- Modify: `mobile/lib/screens/worker/create_gig_screen.dart`
- Modify: `mobile/test/screens/worker/create_gig_screen_test.dart`

**Interfaces:**
- Consumes: `_CreateGigScreenState`, `SLCard`, `SL` theme tokens
- Produces: Header with 4-segment progress bar and `_currentStep` state handling (0: Category/Title, 1: Pricing, 2: Description, 3: Photos)

- [ ] **Step 1: Write test for wizard step progress indicator and navigation**

In `mobile/test/screens/worker/create_gig_screen_test.dart`, add/update test verifying initial step indicator:
```dart
testWidgets('CreateGigScreen renders Step 1 of 4 initially', (tester) async {
  // test implementation verifying "Step 1 of 4" is displayed
});
```

- [ ] **Step 2: Add `_currentStep` state and 4-segment progress bar to `CreateGigScreen`**

In `create_gig_screen.dart`:
Add `int _currentStep = 0;` state variable and helper methods `_nextStep()` and `_prevStep()`.
Add header progress bar rendering 4 horizontal segments (height 5px, radius 99) with `SL.teal` for active/completed steps and `SL.border` for upcoming steps.

- [ ] **Step 3: Run `flutter test test/screens/worker/create_gig_screen_test.dart`**

Run: `flutter test test/screens/worker/create_gig_screen_test.dart`
Expected: PASS

- [ ] **Step 4: Commit changes**

```bash
git add mobile/lib/screens/worker/create_gig_screen.dart mobile/test/screens/worker/create_gig_screen_test.dart
git commit -m "feat: add 4-segment progress bar and step state to CreateGigScreen"
```

---

### Task 2: Refactor Step 1-4 Content Views & Validation Gates

**Files:**
- Modify: `mobile/lib/screens/worker/create_gig_screen.dart`

**Interfaces:**
- Consumes: `_currentStep`
- Produces: Focused step views for Category & Title (Step 1), Pricing & Turnaround (Step 2), Description & Checklist (Step 3), and Photos (Step 4) with per-step validation helpers `_validateStep(int step)`.

- [ ] **Step 1: Implement `_validateStep(int step)` helper**

Add per-step validation logic:
- Step 0 (Category & Title): `_titleCtl.text.trim().length >= 10 && _titleCtl.text.trim().length <= 80`.
- Step 1 (Pricing & Turnaround): Starting price `double.tryParse(_priceCtl.text.trim()) > 0`.
- Step 2 (Description & Checklist): `_descCtl.text.trim().length >= 20 && _descCtl.text.trim().length <= 500`.
- Step 3 (Photos): `_photos.isNotEmpty`.

- [ ] **Step 2: Update body to render only active step view based on `_currentStep`**

Switch body content so only `_buildStep1()`, `_buildStep2()`, `_buildStep3()`, or `_buildStep4()` is rendered based on `_currentStep`.

- [ ] **Step 3: Verify with `flutter analyze`**

Run: `flutter analyze`
Expected: Baseline (2 info issues, 0 errors).

- [ ] **Step 4: Commit changes**

```bash
git add mobile/lib/screens/worker/create_gig_screen.dart
git commit -m "refactor: isolate CreateGigScreen step views and add per-step validation gates"
```

---

### Task 3: Implement Fixed Bottom Navigation Dock

**Files:**
- Modify: `mobile/lib/screens/worker/create_gig_screen.dart`

**Interfaces:**
- Consumes: `_currentStep`, `_nextStep()`, `_prevStep()`, `_save()`
- Produces: Fixed bottom dock container with `Back` button (Steps 2-4) and `Next: [Step Name] →` / `Publish Service Gig` button.

- [ ] **Step 1: Add bottom navigation dock to `CreateGigScreen` Scaffold**

Add `bottomNavigationBar` or bottom fixed `Container` above safe area holding:
- `Back` button: calls `_prevStep()` if `_currentStep > 0`.
- `Next / Publish` button:
  - If `_currentStep < 3`, calls `_nextStep()` (which validates the current step before advancing).
  - If `_currentStep == 3`, calls `_save()` (which validates photos and submits the API request).

- [ ] **Step 2: Run `flutter test` to verify navigation flows**

Run: `flutter test`
Expected: All tests pass.

- [ ] **Step 3: Commit changes**

```bash
git add mobile/lib/screens/worker/create_gig_screen.dart
git commit -m "feat: add fixed bottom navigation dock to CreateGigScreen wizard"
```

---

### Task 4: Comprehensive Verification Loop

- [ ] **Step 1: Run static analysis**

Run: `flutter analyze` from `mobile/`
Expected: 0 errors (baseline 2 info deprecation issues).

- [ ] **Step 2: Run full test suite**

Run: `flutter test` from `mobile/`
Expected: All tests pass cleanly.

- [ ] **Step 3: Commit final verification**

```bash
git commit --allow-empty -m "chore: verify CreateGigScreen multi-step wizard implementation"
```
