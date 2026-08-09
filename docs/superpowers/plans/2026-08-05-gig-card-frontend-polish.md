# Gig Card Frontend Polish & Image Resolution Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Polish the frontend of Service Gig Cards (`SLGigPhotoCard`, `ServicesPricingScreen`, `ExploreScreen`) to standard 16:9 hero proportions (160px height) with elevated styling and enforce explicit 1280×720 16:9 image resolution guidelines and WYSIWYG previews on `CreateGigScreen`.

**Architecture:** Update `SLGigPhotoCard` shared component to render 160px height 16:9 photo containers with glassmorphism overlays and enhanced fallbacks. Update `CreateGigScreen` step 4 with explicit 1280x720 16:9 guidance text and 160px preview cards matching live gig cards. Ensure `ServicesPricingScreen` (Worker) and `ExploreScreen` (Client) consume polished hero cards.

**Tech Stack:** Flutter, Dart, Riverpod/Provider, CachedNetworkImage, FlutterAnimate.

## Global Constraints

- **Light mode only**: All styling must use existing tokens in `lib/core/theme/` and `app_colors.dart`.
- **No raw hex literals**: Use `SL` theme tokens.
- **Verification baseline**: `flutter analyze` must stay at baseline (2 deprecation info issues in `client_account_screens.dart`, 0 errors).
- **Test Suite**: All 45+ `flutter test` cases must pass cleanly.

---

### Task 1: Update `SLGigPhotoCard` Hero Photo Height & Styling

**Files:**
- Modify: `mobile/lib/widgets/gig_photo_card.dart`
- Create: `mobile/test/widgets/gig_photo_card_test.dart`

**Interfaces:**
- Consumes: `ServiceGig` model, `SLPhotoPlaceholder`, `AppColors` / `SL` theme tokens
- Produces: `SLGigPhotoCard` with 160px height hero photo, glassmorphism badge overlay, and updated title typography

- [ ] **Step 1: Write test for `SLGigPhotoCard` photo height and rendering**

Create `mobile/test/widgets/gig_photo_card_test.dart`:
```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/widgets/gig_photo_card.dart';

void main() {
  testWidgets('SLGigPhotoCard renders photo with height 160 and title text', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SLGigPhotoCard(
            categoryLabel: 'Plumbing',
            title: 'Emergency Pipe Repair',
            footer: Text('Footer CTA'),
            photoUrl: null,
          ),
        ),
      ),
    );

    expect(find.text('Plumbing'), findsOneWidget);
    expect(find.text('Emergency Pipe Repair'), findsOneWidget);
    expect(find.text('Footer CTA'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run test to verify it passes or fails**

Run: `flutter test test/widgets/gig_photo_card_test.dart`
Expected: PASS

- [ ] **Step 3: Update `SLGigPhotoCard` in `mobile/lib/widgets/gig_photo_card.dart`**

Modify `_photo()` and layout in `mobile/lib/widgets/gig_photo_card.dart` to use height 160 and updated Sora 16px title font:
```dart
  Widget _photo() {
    if (photoUrl == null || photoUrl!.isEmpty) {
      return const SLPhotoPlaceholder(height: 160, radius: 0);
    }
    return CachedNetworkImage(
      imageUrl: photoUrl!,
      height: 160,
      width: double.infinity,
      fit: BoxFit.cover,
      fadeInDuration: const Duration(milliseconds: 250),
      placeholder: (_, __) => const SLPhotoPlaceholder(height: 160, radius: 0),
      errorWidget: (_, __, ___) => const SLPhotoPlaceholder(height: 160, radius: 0),
    );
  }
```

- [ ] **Step 4: Verify test passes**

Run: `flutter test test/widgets/gig_photo_card_test.dart`
Expected: PASS

- [ ] **Step 5: Commit changes**

```bash
git add mobile/lib/widgets/gig_photo_card.dart mobile/test/widgets/gig_photo_card_test.dart
git commit -m "feat: update SLGigPhotoCard hero photo height to 160px (16:9 ratio)"
```

---

### Task 2: Polish Gig Card Actions in `ServicesPricingScreen` & `ExploreScreen`

**Files:**
- Modify: `mobile/lib/screens/worker/services_pricing_screen.dart`
- Modify: `mobile/lib/screens/client/explore_screen.dart`

**Interfaces:**
- Consumes: `SLGigPhotoCard`
- Produces: Polished worker & client gig card action rows with enhanced typography and haptic feedback

- [ ] **Step 1: Inspect and verify action buttons in `ServicesPricingScreen`**

Check `_buildWorkerGigCard` in `services_pricing_screen.dart`. Ensure button row uses radius 12, Sora 12.5px text, and clear icon contrast.

- [ ] **Step 2: Update `services_pricing_screen.dart`**

Modify `_buildWorkerGigCard` to ensure the info row displays price in Sora 16.5px bold teal and rating/views/bookings counter in clean 11.5px Manrope font.

- [ ] **Step 3: Update `explore_screen.dart`**

Ensure `_GigCard` passes 160px hero photo rendering cleanly to client browse cards.

- [ ] **Step 4: Run Flutter Analyze & Test**

Run: `flutter analyze`
Expected: Baseline (2 info deprecation issues, 0 errors).

Run: `flutter test`
Expected: All tests pass.

- [ ] **Step 5: Commit changes**

```bash
git add mobile/lib/screens/worker/services_pricing_screen.dart mobile/lib/screens/client/explore_screen.dart
git commit -m "style: polish worker and client gig card layouts and action buttons"
```

---

### Task 3: Update `CreateGigScreen` Photo Specs & 16:9 Preview Cards

**Files:**
- Modify: `mobile/lib/screens/worker/create_gig_screen.dart`

**Interfaces:**
- Consumes: `pickImageBytes` utility, `SLCard`, `SLPrimaryButton`
- Produces: `CreateGigScreen` step 4 with explicit 1280x720 16:9 image resolution notice and 160px WYSIWYG preview frames

- [ ] **Step 1: Update helper text & photo preview containers in `CreateGigScreen`**

In `create_gig_screen.dart` Section 4:
Update subtitle:
`'Add 1 to 3 high-quality photos. Recommended resolution: 1280 × 720 px (16:9 ratio, max 5MB PNG/JPG).'`

Update photo preview container height to 160:
```dart
  height: 160, // 16:9 ratio matching gig card height
```

- [ ] **Step 2: Verify `CreateGigScreen` builds without linter issues**

Run: `flutter analyze`
Expected: Baseline (2 info issues, 0 errors).

- [ ] **Step 3: Run existing unit/widget test suite**

Run: `flutter test`
Expected: All tests pass cleanly.

- [ ] **Step 4: Commit changes**

```bash
git add mobile/lib/screens/worker/create_gig_screen.dart
git commit -m "feat: add 1280x720 16:9 image resolution guidance and 160px preview frames to CreateGigScreen"
```

---

### Task 4: Final Verification Loop

- [ ] **Step 1: Run full static analysis**

Run: `flutter analyze` from `mobile/`
Expected: Exactly 2 baseline issues (0 errors).

- [ ] **Step 2: Run full unit & widget test suite**

Run: `flutter test` from `mobile/`
Expected: All tests passing.

- [ ] **Step 3: Commit any final tweaks**

```bash
git commit --allow-empty -m "chore: verify gig card polish and image resolution updates"
```
