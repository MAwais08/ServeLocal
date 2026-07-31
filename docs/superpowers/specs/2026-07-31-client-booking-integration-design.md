# Client Direct Booking Integration Design Spec

**Date**: 2026-07-31  
**Subsystem**: Mobile Client Experience & Booking Engine  
**Status**: Approved  

---

## 1. Goal & Overview

Integrate the mobile app's **Client Direct Booking Flow** with the live Express/PostgreSQL backend API (`/api/bookings`). 

This replaces all mock booking data in `my_bookings_screen.dart`, `booking_time_screen.dart`, and `booking_summary_screen.dart` with end-to-end live API calls:
- Creating a booking (`POST /api/bookings`)
- Listing client bookings (`GET /api/bookings`)
- Cancelling a booking (`POST /api/bookings/:id/cancel`)

---

## 2. API Schema Contracts & Backend Mapping

### 2.1 Backend Endpoint `POST /api/bookings`
- **Auth**: Requires JWT (`Authorization: Bearer <token>`) with `CLIENT` role.
- **Request Body (Zod `createBookingSchema`)**:
  ```json
  {
    "workerId": "uuid-string",
    "scheduledAt": "2026-08-01T10:00:00.000Z",
    "address": "123 Main St, San Francisco, CA",
    "description": "Standard Plumbing & Leak Inspection",
    "photoUrl": "https://res.cloudinary.com/..."
  }
  ```
- **Response (201 Created)**: Returns created `Booking` record.

### 2.2 Backend Endpoint `GET /api/bookings`
- **Auth**: Requires JWT with `CLIENT` or `WORKER` role.
- **Response (200 OK)**: Returns array of `Booking` objects sorted newest first, including `worker` relation payload (`id`, `fullName`, `avatarUrl`, `phone`, `trade`, `visitFee`).

### 2.3 Backend Endpoint `POST /api/bookings/:id/cancel`
- **Auth**: Requires JWT. Validates caller is either client or worker on the booking.
- **Response (200 OK)**: Sets `status` to `CANCELLED` and returns updated `Booking`.

---

## 3. Data Serialization & State Management

### 3.1 Model Updates (`mobile/lib/models/models.dart`)
Update `Booking.fromJson(Map<String, dynamic> json)`:
- `id`: `json['id'] as String`
- `ref`: Short reference derived from `id` (e.g. `BK-#${id.substring(0, 6).toUpperCase()}`)
- `workerId`: `json['workerId'] as String`
- `scheduledAt`: `DateTime.parse(json['scheduledAt'])`
- `dateLabel` / `timeLabel`: Formatted from `scheduledAt` (e.g. `"Sat, Aug 1"`, `"10:00 AM"`)
- `address`: `json['address'] as String`
- `description`: `json['description'] as String`
- `status`: Mapped from backend `BookingStatus` (`PENDING`, `ACCEPTED`, `DECLINED`, `COMPLETED`, `CANCELLED`)
- `finalAmount`: `json['finalAmount']` decimal or `json['worker']?['visitFee']`

### 3.2 Service Layer (`mobile/lib/services/booking_service.dart`)
- `createBooking({required String workerId, required String scheduledAt, required String address, required String description, String? photoUrl})`
- `fetchBookings()`
- `cancelBooking(String bookingId)`

### 3.3 State Management (`mobile/lib/state/app_state.dart` - `BookingController`)
- `List<Booking> upcomingBookings`: Bookings where `status == PENDING` or `status == ACCEPTED`.
- `List<Booking> pastBookings`: Bookings where `status == COMPLETED`, `status == DECLINED`, or `status == CANCELLED`.
- `bool isLoading`
- `bool hasLoadedBookings`
- `String? errorMessage`
- `Future<void> loadBookings()`
- `Future<Booking> submitBooking(BookingDraft draft)`
- `Future<void> cancelBooking(String id)`

---

## 4. UI Screen Wiring

1. **`explore_screen.dart` / `worker_gig_details_screen.dart`**:
   - Tapping **Book Now** sets `BookingDraft.workerId` to `gig.workerId` and pre-fills `serviceLabel` with `gig.title`.

2. **`booking_time_screen.dart`**:
   - Date selector (e.g. *"Tomorrow, Aug 1"*) and time slot selector (e.g. *"10:00 AM"*) convert selected local date and hour into an ISO 8601 UTC string `scheduledAt` on `BookingDraft`.

3. **`booking_summary_screen.dart`**:
   - Tapping **Confirm & Book ($0 online)** invokes `context.read<BookingController>().submitBooking(draft)`.
   - Shows progress spinner during API request.
   - On success, surfaces a success snackbar and navigates to `my_bookings_screen.dart`.
   - On failure, displays error snackbar with API error message.

4. **`my_bookings_screen.dart`**:
   - On init, triggers `context.read<BookingController>().loadBookings()`.
   - Renders live `upcomingBookings` under the **Upcoming** tab and `pastBookings` under the **Past** tab.
   - Tapping **Cancel Booking** calls `cancelBooking(id)` and updates tab lists live.

---

## 5. Verification Plan

### Automated Tests
- Backend Jest integration tests: `cd backend && npm test`
- Mobile widget/unit tests: `cd mobile && flutter test`
- Mobile static analysis: `cd mobile && flutter analyze`

### Manual Verification
- Book a service gig on mobile web / emulator.
- Confirm booking is persisted in Neon PostgreSQL `bookings` table.
- Verify booking appears in client's **Upcoming** tab on **My Bookings** screen.
