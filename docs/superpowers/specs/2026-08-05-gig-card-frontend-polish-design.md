# Gig Card Frontend Polish & Image Resolution Spec

## Overview
This design spec defines the visual polish for Worker/Client Service Gig Cards (`SLGigPhotoCard`, `ServicesPricingScreen`, `ExploreScreen`) and formalizes the image resolution guidelines and upload UX on the Create/Edit Gig screen (`CreateGigScreen`).

---

## 1. Image Resolution & Acceptance Requirements

### Specifications
| Parameter | Requirement |
| --- | --- |
| **Recommended Resolution** | **1280 × 720 px** (HD 16:9 aspect ratio) |
| **Minimum Resolution** | **640 × 360 px** |
| **Maximum File Size** | **5 MB** per image |
| **Supported File Formats** | **PNG, JPG, JPEG, WEBP** |
| **Aspect Ratio** | **16:9** landscape |
| **Photo Quantity** | Minimum **1 mandatory**, maximum **3 photos** per gig |

### Upload Flow UX (`mobile/lib/screens/worker/create_gig_screen.dart`)
- **Helper Text**: Step 4 photo section explicitly displays: `"Add 1 to 3 high-quality photos showing your service work. Recommended resolution: 1280 × 720 px (16:9 ratio, max 5MB PNG/JPG)."`
- **16:9 Preview Frame**: Image preview containers elevated to **160px height** (matching the card photo display aspect ratio) with `BoxFit.cover` so workers get an exact WYSIWYG preview before publishing.
- **Validation**: Enforces `_photos.isNotEmpty` check before calling `createGig`/`updateGig`.

---

## 2. Gig Card Visual Architecture & Polish

### Shared Photo Hero Card (`mobile/lib/widgets/gig_photo_card.dart`)
- **Photo Container Height**: Increased from `120px` to `160px` to maintain standard 16:9 hero proportions without vertical clipping.
- **Border Radius**: 14px rounded corners (`AppRadius.card`).
- **Placeholder / Fallback State**: `SLPhotoPlaceholder(height: 160, radius: 14)` with fallback icon and teal background tint.
- **Top-Left Category Badge**: `Colors.white.withValues(alpha: 0.92)` glassmorphism chip, 11.5px bold Manrope text, teal accent.
- **Top-Right Control Container**: Glassmorphism container (`Colors.white.withValues(alpha: 0.92)`) holding:
  - **Worker View**: `Switch.adaptive` (active/pause toggle with light haptic feedback).
  - **Client View**: Heart icon button (`Icons.favorite_rounded` / `Icons.favorite_border_rounded`) with elastic scale animation on toggle.

### Content & Typography
- **Gig Title**: `SL.sora(16, weight: FontWeight.w800, color: SL.ink)` with `maxLines: 2` and `overflow: TextOverflow.ellipsis`.
- **Description Snippet**: `SL.manrope(12.5, color: SL.body, height: 1.45)` with `maxLines: 2`.
- **Price & Turnaround**: Highlighted starting price in Sora 16.5px bold teal (`SL.teal`), rate type badge, and turnaround time pill (`< 2 hrs`).
- **Performance Bar**: Metric badges for impressions/views, bookings, and rating `4.9 ★ (12)`.
- **Included Checklist Chips**: Mint background pills (`#E0F2F1`) with check icons for `whatsIncluded` items.
- **Action CTA Row**:
  - Worker view: `Bookings (X)` (primary teal) and `View Details` (outlined card button).
  - Client view: `Book Service` (primary teal) and `View Details` (outlined card button).

---

## 3. Files Modified
- `mobile/lib/widgets/gig_photo_card.dart` — hero photo height updated to 160px, enhanced photo placeholder and styling.
- `mobile/lib/screens/worker/services_pricing_screen.dart` — worker gig card polish and action button alignment.
- `mobile/lib/screens/client/explore_screen.dart` — client browse gig card polish.
- `mobile/lib/screens/worker/create_gig_screen.dart` — explicit 1280x720 16:9 image resolution guidance, 160px preview frames, and upload button styling.

---

## 4. Verification Plan

### Automated Tests
- Run `flutter analyze` from `mobile/` — must return exactly **2 pre-existing deprecation warnings** (0 errors).
- Run `flutter test` from `mobile/` — must pass all **45 tests**.

### Manual Verification
- Test creating a gig with 1, 2, and 3 photos on `CreateGigScreen`, verifying resolution helper text and 160px WYSIWYG preview frames.
- Test browsing listed gigs on `ServicesPricingScreen` (Worker) and `ExploreScreen` (Client), verifying photo rendering, category badge contrast, and button interactions.
