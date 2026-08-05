# Create/Edit Service Gig Multi-Step Wizard Design Spec

## Overview
This design spec refactors the Worker Create/Edit Service Gig screen (`CreateGigScreen` in `mobile/lib/screens/worker/create_gig_screen.dart`) from a single long scrollable page into a clean, focused **4-step wizard experience**.

---

## 1. UX & Visual Architecture

### Header & Step Indicator
- **Header Title**: `"Create New Service Gig"` (or `"Edit Service Gig"` when updating).
- **Step Subtitle**: Displays active step name dynamically:
  - Step 1: `Step 1 of 4 · Category & Title`
  - Step 2: `Step 2 of 4 · Pricing & Turnaround`
  - Step 3: `Step 3 of 4 · Description & Checklist`
  - Step 4: `Step 4 of 4 · Photos & Portfolio`
- **4-Segment Progress Bar**: 4 horizontal bar segments (height 5px, radius 99) at top of header. Active/completed steps fill with vivid mint teal (`SL.teal`), upcoming steps remain light grey (`SL.border`).

---

## 2. Step Breakdown & Form Content

### Step 1: Category & Title
- **Category Chips**: Horizontal scrollable chips for Plumbing, Electrical, Appliance Repair, Cleaning, HVAC, Lawn Care, Carpentry.
- **Gig Title Field**: `SLTextField` with title icon, character counter (`0/80 chars`), and validation (10–80 chars required).

### Step 2: Pricing & Turnaround
- **Starting Price**: `SLTextField` with `$ ` prefix, digits-only input formatter, and validation (> $0 required).
- **Rate Type Selector**: Container showing active rate type (`Flat Rate`, `Visit Fee`, `Hourly`) with arrow icon; opens modal bottom sheet picker.
- **Turnaround Guarantee**: Horizontal selector chips (`< 2 hrs`, `Same Day`, `1-2 Days`).

### Step 3: Description & Checklist
- **Detailed Description**: `SLTextField` (maxLines: 4) with character counter (`0/500 chars`) and validation (20–500 chars required).
- **What's Included Checklist**: Input text field + `+ Add` button; displays added points as removable mint tag pills (`#E0F2F1`).

### Step 4: Photos & Portfolio
- **Resolution Guidance**: Banner displaying `"Add 1 to 3 high-quality photos. Recommended resolution: 1280 × 720 px (16:9 aspect ratio, max 5MB PNG/JPG)."`
- **16:9 Preview Cards**: 160px height preview cards with `BoxFit.cover` matching live gig card proportions.
- **Upload Button**: 120px height dropzone container with centered icon and helper text (`PNG / JPG / WEBP up to 5MB`).
- **Validation**: Enforces minimum 1 mandatory photo check before saving.

---

## 3. Navigation Dock & Action Handlers

### Fixed Bottom Dock
- Positioned at screen bottom above safe area with white surface background and soft elevation shadow (`BoxShadow(color: Color(0x0C082C34), blurRadius: 16)`).
- **Back Button**: Appears on Steps 2, 3, and 4 to navigate to previous step.
- **Next / Publish Button**:
  - Steps 1–3: Displays `"Next: [Next Step Name] →"`. Validates current step fields before advancing.
  - Step 4: Displays `"Publish Service Gig"` (or `"Save Gig Changes"`) with loading indicator during API save.

---

## 4. Files Modified
- `mobile/lib/screens/worker/create_gig_screen.dart` — complete multi-step wizard refactor.
- `mobile/test/screens/worker/create_gig_screen_test.dart` — widget tests for step navigation, validation gates, and gig publishing.

---

## 5. Verification Plan

### Automated Tests
- Run `flutter analyze` from `mobile/` — must return exactly **2 pre-existing deprecation warnings** (0 errors).
- Run `flutter test` from `mobile/` — all existing test suite must pass cleanly.

### Manual Verification
- Test navigating through Step 1 → Step 2 → Step 3 → Step 4.
- Test validation failures on each step (e.g. title < 10 chars, price = 0, description < 20 chars, 0 photos).
- Verify publishing a new gig and saving changes to an existing gig.
