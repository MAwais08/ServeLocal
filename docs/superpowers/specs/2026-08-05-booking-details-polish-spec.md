# Job Details Screen Polish & Form Validation Spec

## Overview
This design spec polishes **`BookingDetailsScreen` (`/booking/details`)**, enhancing the Service Address card, transforming issue suggestions into subtle hint chips, upgrading the Problem Photos section with 16:9 preview frames and count badges, and enforcing full form validation for address, issue title, and description.

---

## 1. UX & Visual Architecture

### A. Service Address Card Polish & Validation
- **Live Location Button**: Mint pill badge (`#E0F2F1`) with location pin icon and loading spinner during GPS lookup.
- **Saved Address Quick Fill**: Tapping a saved address chip ("Home", "Work") fills `_addressCtl.text`.
- **Validation**: Address field is mandatory with minimum 5 characters requirement (`"Please enter a valid service address"`).

### B. "What's the Issue?" Card & Suggestion Hints
- **Input Field**: Focus-glow `SLTextField` with construction icon.
- **Suggestion Hint Chips**: Styled as soft hint badges (`💡 Hint: Tap to fill...`). Tapping a suggestion fills `_issueCtl.text` as a quick fill hint.
- **Validation**: Issue title is mandatory with minimum 3 characters requirement.

### C. Problem Photos (Optional) Card
- **Header & Counter**: Displays `"Problem Photos (Optional)"` with dynamic badge `${_photos.length}/3 Photos`.
- **16:9 Photo Previews**: Rendered in 16:9 ratio photo frames with rounded corners (`12px`) and close remove button (`Icons.close_rounded`).
- **Dropzone Card**: Centered add icon with `"Add Photo"` label and resolution guidance (`PNG/JPG up to 5MB`). Limit maximum 3 photos.

### D. "Describe the Issue" Card & Validation
- **Header & Counter**: Row displaying `"Describe the issue"` and `${_descriptionCtl.text.length}/500 chars`.
- **Validation Rules**:
  - Description is mandatory (`"Please describe the issue for the pro"`).
  - Minimum length: 10 characters (`"Description must be at least 10 characters"`).
  - Maximum length: 500 characters (`"Description cannot exceed 500 characters"`).

---

## 2. Files Modified
- `mobile/lib/screens/client/booking_details_screen.dart` — complete job details form polish & validation.
- `mobile/test/screens/client/booking_details_screen_test.dart` — widget tests for form validation and issue hints.

---

## 3. Verification Plan
- `flutter analyze` — 0 errors.
- `flutter test` — all test suite passing.
