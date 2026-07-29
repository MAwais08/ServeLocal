# Design Spec: Client Navigation & Page Architecture Redesign

**Date**: 2026-07-29  
**Target Subsystem**: Mobile App (`mobile/lib/screens/client/`, `mobile/lib/widgets/nav_bars.dart`, `mobile/lib/routes.dart`)

---

## 1. Overview & Business Goals

The ServLocal client mobile app experience requires a structured, user-friendly, and modern navigation architecture. Direct worker hiring (Bookings) and reverse-marketplace job postings (Job Posts) are grouped into intuitive navbar tabs so clients can manage their jobs without digging through the Account screen.

---

## 2. Navigation Architecture (5 Client Tabs)

The floating navigation bar (`ClientNavBar`) in `mobile/lib/widgets/nav_bars.dart` uses a 5-tab structure:

```
[ 1. Home ] ─── [ 2. Explore & Hire ] ─── [ 3. Job Posts ] ─── [ 4. Chats ] ─── [ 5. Account ]
```

### Tab 1: Home (`Routes.home`)
- **Header**: Gradient header with interactive location picker (modal with 1-tap GPS auto-detection).
- **Search Bar**: Tap opens search in Explore tab.
- **Service Categories Grid**: Quick access to top services (Plumbing, Electrical, Cleaning, etc.).
- **Zero Commission Banner**: Explains flat $5/month worker fee & cash-first UX.
- **Post Job Card**: Direct entrance to `post_job_screen.dart`.
- **Carousels & Highlights**: Top Rated Pros, Emergency 24/7, Most Booked Pros.

### Tab 2: Explore & Hire (`Routes.explore`)
- **Header Selector**: Top segment pills: `Explore Pros` | `Direct Bookings`
- **Explore Pros View**: Search bar, category keyword chips (Leak Repair, Drain, etc.), sorting options (Rating, Distance, Availability, Price), pro cards with 1-tap "Book Now" and "Message" actions.
- **Direct Bookings View**: Integrated `my_bookings_screen.dart` view showing:
  - **Upcoming**: Active direct appointments with status badges (Confirmed, Pending, Proposed).
  - **Past**: History of completed direct bookings with "Book Again" & "Leave Review" actions.

### Tab 3: My Job Posts (`Routes.clientJobs`)
- **Primary Function**: Dedicated reverse-marketplace hub for client-posted jobs.
- **Top Banner**: `+ Post a new job` CTA card.
- **Status Filters**: `All` | `Active` | `In Progress` | `Completed`
- **Job Cards**: Title, category, location, urgency tag, budget, views count, offers count.
- **Actions**:
  - `View X Pro Offers →` (opens `job_offers_screen.dart`).
  - Tap card opens modal bottom sheet with full job description & specs.

### Tab 4: Chats (`Routes.messages`)
- **Conversations Inbox**: Filter by `All` | `Unread` | `Bookings`, search by name.
- **Thread Rows**: Partner avatar, online dot, unread count badge, last message snippet.
- **Chat Screen (`chat_screen.dart`)**: Dynamic thread loading based on selected partner, text messaging, photo upload, in-chat price quotes (`_QuoteCard`), and appointment proposals (`_AppointmentCard`).

### Tab 5: Account (`Routes.account`)
- **Profile Header**: User avatar with upload/camera badge, name, email, edit profile button.
- **Stats Summary Card**: Total Bookings, Favourite Pros count, Saved Addresses count.
- **Activity & Preferences Menu**:
  - `Saved Addresses` (`Routes.savedAddresses`)
  - `Favourite Workers` (`Routes.favourites`)
  - `Notifications` (`Routes.notifications`)
  - `App Settings` (`Routes.settings`)
  - `Help & Support` (`Routes.support`)
- **Logout Action**: Clean session reset.

---

## 3. Data & State Flow

- **SessionState** (`lib/state/app_state.dart`): User profile details & avatar.
- **CatalogController**: Favourite pros list, searching, viewing pro profiles.
- **BookingController**: Direct booking draft, upcoming bookings list, past bookings, chat quote confirmations.
- **JobController**: Posted jobs list (`_posts`), draft job creation, status updates.
- **ChatController**: Active thread name (`activeThread`), message threads map (`_threads`), thread opening (`open(String partner)`).

---

## 4. UI Design System Tokens

- **Primary Accent**: Teal `#0097A7` (`SL.teal`)
- **Dark Surface**: Navy `#082C34` (`SL.navy`)
- **Typography**: Sora (Headers/Display) + Manrope (Body/Labels)
- **Cards & Elevation**: `SLCard` with `SL.cardShadow` & 18px border radius
- **Pills & Badges**: 99px full circular border radius (`SLHeaderPill`, `SLStatusBadge`)

---

## 5. Verification Plan

1. **Static Analysis**: `flutter analyze` must report 0 issues.
2. **Automated Tests**: `flutter test` must pass all test suites.
3. **Manual Flow Check**: Verify smooth tab switching across all 5 bottom navbar items.
