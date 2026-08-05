# Create/Edit Gig Mobile Wizard Redesign Spec

## Overview
This design spec refactors `CreateGigScreen` (`mobile/lib/screens/worker/create_gig_screen.dart`) into a mobile-first 4-step wizard with visual category selection cards, pro-tip guidance banners, live card preview, and zero badge overflow clipping.

---

## 1. UI & Mobile Layout Architecture

### Step Header & Progress Stepper
- **Dynamic Header Title**: `"Create New Service Gig"` (or `"Edit Service Gig"`).
- **Step Subtitle**: Displays active step name dynamically:
  - Step 1: `Step 1 of 4 · Category & Title`
  - Step 2: `Step 2 of 4 · Pricing & Turnaround`
  - Step 3: `Step 3 of 4 · Description & Checklist`
  - Step 4: `Step 4 of 4 · Photos & Portfolio`
- **4-Segment Mint Progress Bar**: 4 horizontal bar segments (height 5px, radius 99) in the header, active steps filled with `SL.teal`.

---

## 2. Step Breakdown & Mobile Features

### Step 1: Category Cards Grid & Title
- **Visual Category Grid (2 Columns)**:
  - Cards for all available categories: Plumbing, Electrical, Appliance Repair, Cleaning, HVAC, Lawn Care, Carpentry, Painting.
  - Active card features mint tint (`#E0F2F1`), 1.6px `SL.teal` border, category icon, and checkmark badge.
- **Gig Title Field**: `SLTextField` with title icon, character counter (`0/80 chars`), and validation (10–80 chars required).
- **Pro-Tip Banner**: `"💡 Pro Tip: Specific titles (e.g. 'Emergency Pipe Leak & Burst Repair') get 3× more client bookings."`

### Step 2: Pricing & Turnaround Guarantee
- **Starting Price & Rate Type**:
  - Starting price input with `$ ` prefix + Rate Type modal picker (`Flat Rate`, `Visit Fee`, `Hourly`).
- **Turnaround Guarantee Selector Cards**: Visual selector cards for `< 2 hrs`, `Same Day`, `1-2 Days`.
- **Speed Badge Info Card**: `"⚡ Speed Badge: Gigs with '< 2 hrs' turnaround are highlighted with an active badge on Explore."`

### Step 3: Description & Checklist
- **Detailed Description**: Multiline textarea (`20–500 chars`).
- **What's Included Checklist**: Input text field + `+ Add` button; displays added points as removable mint tag pills (`#E0F2F1`).
- **Trust Tip Banner**: `"✓ Transparency Tip: Listing 3+ included items builds client trust and boosts conversion rate."`

### Step 4: Photos & Portfolio with Live Card Preview
- **Badge Overflow Fix**: Clean header layout `Step 4 · Photos & Portfolio` with badge `X/3 Photos` (no clipping).
- **Resolution Guidance**: Banner displaying `"Add 1 to 3 high-quality photos. Recommended resolution: 1280 × 720 px (16:9 aspect ratio, max 5MB PNG/JPG)."`
- **16:9 WYSIWYG Photo Previews**: 160px height preview cards with `BoxFit.cover`.
- **Live Card Preview Box**: Real-time live card preview at the bottom showing how the gig will look on the live Explore page.

---

## 3. Fixed Bottom Navigation Dock

- Pinned at bottom above safe area with white surface background and soft shadow (`BoxShadow(color: Color(0x0C082C34), blurRadius: 16)`).
- **Back Button** (`SLSecondaryButton`): Appears on Steps 2, 3, and 4.
- **Next / Publish Button** (`SLPrimaryButton`): Displays `"Next: [Step Name] →"` (or `"Publish Service Gig"` on Step 4) with per-step validation gates.

---

## 4. Files Modified
- `mobile/lib/screens/worker/create_gig_screen.dart` — mobile wizard redesign with category grid, pro tips, and live preview.
- `mobile/test/screens/worker/create_gig_screen_test.dart` — widget tests for category grid selection, wizard navigation, and publishing.

---

## 5. Verification Plan

### Automated Tests
- Run `flutter analyze` from `mobile/` — must return 0 errors (baseline 2 info deprecation issues).
- Run `flutter test` from `mobile/` — all existing test suite must pass cleanly.

### Manual Verification
- Verify category grid selection on Step 1.
- Test wizard navigation (Step 1 → 2 → 3 → 4) and validation error handling.
- Verify live preview rendering on Step 4.
