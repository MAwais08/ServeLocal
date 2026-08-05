# Create/Edit Service Gig Mobile Wizard Redesign Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redesign the `CreateGigScreen` mobile wizard with a 2-column visual category cards grid on Step 1, pro-tip guidance banners on Steps 1–3, zero Step 4 badge overflow clipping, and a live `SLGigPhotoCard` preview box on Step 4.

**Architecture:** Update `_CreateGigScreenState` in `mobile/lib/screens/worker/create_gig_screen.dart`:
- Replace horizontal category chips with a 2-column `GridView.count` category card selector.
- Add pro-tip info banners to fill vertical space intentionally on Steps 1–3.
- Clean up Step 4 header badges to prevent overflow clipping.
- Add a live real-time `SLGigPhotoCard` preview card at the bottom of Step 4.

**Tech Stack:** Flutter, Dart, Provider, SL theme tokens (`lib/core/theme/`).

## Global Constraints

- **Light mode only**: Styling must use existing tokens in `lib/core/theme/` and `app_colors.dart`.
- **No raw hex literals**: Use `SL` theme tokens.
- **Verification baseline**: `flutter analyze` must stay at baseline (2 deprecation info issues in `client_account_screens.dart`, 0 errors).
- **Test Suite**: All existing `flutter test` cases must pass cleanly.

---

### Task 1: Build 2-Column Visual Category Grid for Step 1

**Files:**
- Modify: `mobile/lib/screens/worker/create_gig_screen.dart`
- Modify: `mobile/test/screens/worker/create_gig_screen_test.dart`

**Interfaces:**
- Consumes: `_categoryDetails`, `_category`
- Produces: 2-column visual category card selector grid on Step 1

- [ ] **Step 1: Update `_categoryDetails` to include all 8 categories with icons**

Add Painting category: `(name: 'Painting', icon: Icons.format_paint_rounded)`.

- [ ] **Step 2: Implement 2-column category grid in `_buildStep1()`**

Replace horizontal scrollable chips with a 2-column grid (`GridView.count(crossAxisCount: 2, shrinkWrap: true, ...)` or `Wrap` with `calc` width) rendering visual category cards:
Each card features category icon, title, active mint tint (`#E0F2F1`), teal border (`1.6px`), and checkmark badge when selected.

- [ ] **Step 3: Run `flutter test test/screens/worker/create_gig_screen_test.dart`**

Run: `flutter test test/screens/worker/create_gig_screen_test.dart`
Expected: PASS

- [ ] **Step 4: Commit changes**

```bash
git add mobile/lib/screens/worker/create_gig_screen.dart mobile/test/screens/worker/create_gig_screen_test.dart
git commit -m "feat: add 2-column visual category cards grid to CreateGigScreen Step 1"
```

---

### Task 2: Add Pro-Tip Guidance Banners for Steps 1, 2, and 3

**Files:**
- Modify: `mobile/lib/screens/worker/create_gig_screen.dart`

**Interfaces:**
- Consumes: `SLCard`, `SL` theme tokens
- Produces: Pro-tip info cards on Steps 1, 2, and 3 filling vertical space purposefully

- [ ] **Step 1: Add `_buildProTipBanner` helper method**

Create `_buildProTipBanner({required IconData icon, required String title, required String message})`:
Mint-tinted card (`#E0F2F1`) with soft border (`SL.teal.withValues(alpha: .3)`), icon, bold Sora title, and Manrope description text.

- [ ] **Step 2: Embed Pro-Tip banners into `_buildStep1()`, `_buildStep2()`, and `_buildStep3()`**

- Step 1: *"💡 Pro Tip: Specific titles (e.g. 'Emergency Pipe Leak & Burst Repair') get 3× more client bookings."*
- Step 2: *"⚡ Speed Badge: Gigs with '< 2 hrs' turnaround are highlighted with an active badge on Explore."*
- Step 3: *"✓ Transparency Tip: Listing 3+ included items builds client trust and boosts conversion rate."*

- [ ] **Step 3: Run `flutter analyze`**

Run: `flutter analyze`
Expected: Baseline (2 info issues, 0 errors).

- [ ] **Step 4: Commit changes**

```bash
git add mobile/lib/screens/worker/create_gig_screen.dart
git commit -m "feat: add pro-tip seller guidance banners to wizard steps 1-3"
```

---

### Task 3: Fix Step 4 Badge Overflow & Add Live Card Preview Box

**Files:**
- Modify: `mobile/lib/screens/worker/create_gig_screen.dart`

**Interfaces:**
- Consumes: `SLGigPhotoCard`, `ServiceGig` state
- Produces: Clean Step 4 header without badge overflow clipping and live real-time `SLGigPhotoCard` preview box at the bottom of Step 4.

- [ ] **Step 1: Clean up Step 4 header badge rendering**

Fix Step 4 header row to use clean wrap/flex spacing for `${_photos.length}/3 Photos (1 min)` tag without clipping or overlapping warning icons.

- [ ] **Step 2: Add Live Card Preview Box at bottom of `_buildStep4()`**

Add a live preview container:
Header: *"👁️ Live Marketplace Preview"*
Body: `SLGigPhotoCard` rendering current `_category`, `_titleCtl.text`, `_priceCtl.text`, `_priceType`, `_turnaround`, `_points`, and `_photos` in real-time.

- [ ] **Step 3: Run `flutter analyze` and `flutter test`**

Run: `flutter analyze`
Expected: Baseline (2 info issues, 0 errors).

Run: `flutter test test/screens/worker/create_gig_screen_test.dart`
Expected: PASS.

- [ ] **Step 4: Commit changes**

```bash
git add mobile/lib/screens/worker/create_gig_screen.dart
git commit -m "feat: fix Step 4 badge overflow and add live gig card preview box"
```

---

### Task 4: Final Verification Loop

- [ ] **Step 1: Run static analysis**

Run: `flutter analyze` from `mobile/`
Expected: 0 errors (baseline 2 info deprecation issues).

- [ ] **Step 2: Run full test suite**

Run: `flutter test` from `mobile/`
Expected: All tests pass cleanly.

- [ ] **Step 3: Commit final verification**

```bash
git commit --allow-empty -m "chore: verify CreateGigScreen mobile wizard redesign"
```
