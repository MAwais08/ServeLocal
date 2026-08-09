# Booking Confirm Screen Redesign Spec

## Overview
This design spec elevates **`BookingConfirmScreen` (`/booking/confirm`)**, transforming the review & confirmation page into a state-of-the-art summary experience. It introduces a rich worker hero card, structured icon-based booking overview card with quick edit links, zero-commission pricing breakdown box, and high-visibility cash payment guarantee.

---

## 1. Visual & UX Architecture

### A. Worker Hero Card
- **Avatar & Verified Badge**: 52px avatar with `✓ Verified Local Pro` mint badge (`#E0F2F1`).
- **Response Speed**: `⚡ Responds < 30m` pill.
- **Rating**: `★ 4.9 (24 reviews)`.

### B. Booking Overview Card
- **Header & Edit CTA**: Row with `📋 Booking Overview` title and `Edit` button (`onTap: () => Navigator.pop(context)`).
- **Icon-Driven Details Grid**:
  - 🛠️ **Service**: `draft.serviceLabel` (e.g. `Leak Repair`) with mint category pill.
  - 📅 **Date & Time**: `${draft.dateLabel} · ${draft.timeLabel}` in bold `SL.tealDeep` text.
  - 📍 **Service Address**: `draft.address` with location icon.
  - ⏱️ **Est. Duration**: `45 min (Standard inspection)`.

### C. Pricing & Zero Commission Breakdown
- **Header**: `💰 Pricing Summary`.
- **Visit Fee**: `_money(draft.visitFee)` with `"Diagnostic & on-site visit"` caption.
- **Platform Fee**: `$0.00` styled in a vivid green badge (`#E8F5E9`) with `"0% Commission 🎉"` tag.
- **Estimated Total Banner**: Elevated mint surface container (`#E0F2F1`) displaying `Estimated Total` (`$100`) in 18px `SL.tealDeep` with `"Pay in cash upon job completion"` subtext.

### D. Cash Guarantee & Final CTA
- **Cash Payment Banner**: Green surface card with `Icons.payments_rounded` icon, bold headline `"Direct Cash Payment to Pro"`, and `"ServeLocal never touches your money — 100% goes to worker"`.
- **Primary CTA**: `"Send Booking Request →"` with subtext `"🔒 Free to request · Worker will confirm via chat"`.

---

## 2. Files Modified
- `mobile/lib/screens/client/booking_confirm_screen.dart` — complete review & confirm redesign.
- `mobile/test/screens/client/booking_confirm_screen_test.dart` — widget tests for summary display and submission.

---

## 3. Verification Plan
- `flutter analyze` — 0 errors.
- `flutter test` — all test suite passing.
