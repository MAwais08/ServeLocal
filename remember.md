# REMEMBER.md — ServLocal Project Memory & Status

This document tracks persistent context, architectural conventions, subsystem statuses, and verification bars for **ServLocal**.

---

## 1. What ServLocal Is

A **zero-commission local services marketplace** (TaskRabbit / Thumbtack style) for the US market.
- **Worker Billing**: Workers pay a flat $5/month subscription via Stripe to be listed and browse jobs.
- **Client Job Payments**: Clients pay workers **directly in cash** for completed jobs. The platform never handles job payments or takes a commission.
- **Market & Currency**: US market only. Phone numbers are stored in E.164 (`+1XXXXXXXXXX`); currency is always USD ($).

---

## 2. Verification Bars

Before declaring any feature slice complete, run these verification commands and ensure they pass:

| Subsystem | Command | Expected Result |
| :--- | :--- | :--- |
| **Backend API** | `cd backend && npm test` | **241 passing** Jest integration tests against Neon PostgreSQL |
| **Mobile App** | `cd mobile && flutter analyze` | **0 errors**, exactly 2 pre-existing baseline deprecation warnings |
| **Mobile App** | `cd mobile && flutter test` | **45 passing** unit and widget tests |

---

## 3. Subsystem Status Summary

| Subsystem | Status | Description |
| :--- | :--- | :--- |
| **Auth & User Profiles** | `DONE` | Signup, login, JWT issuance, phone OTP, password reset, client location, avatar upload |
| **Marketplace Core** | `DONE` | Categories, worker search, direct booking lifecycle, favourites |
| **Worker Operations & Reviews** | `DONE` | Accept/decline/complete job, bidirectional reviews, aggregate ratings |
| **Worker Subscription Billing** | `DONE` | Stripe checkout (30-day trial), webhook lifecycle, search visibility gating |
| **Chat Subsystem** | `DONE` | Client↔Worker text messaging, Cloudinary image upload, quote/appointment cards |
| **Job Marketplace (Reverse)** | `DONE` | `JobPost`, `JobOffer`, `AppointmentRequest`, `Booking` creation |
| **Admin Backend** | `DONE` | Worker verification, user management (suspend/unsuspend), category management, revenue dashboard |
| **Worker Service Gigs** | `DONE` | `/api/gigs` CRUD, Cloudinary photo uploads, Prisma `Gig` model (`turnaround`, `whatsIncluded` text array, `GigPriceType`), mobile screens wired (`create_gig_screen.dart`, `services_pricing_screen.dart`, `worker_gig_details_screen.dart`, `explore_screen.dart`) |

---

## 4. Key Architectural & Code Conventions

- **Token Sharing (`ApiClient`)**: All mobile API clients share the authenticated JWT token via static helper `ApiClient.setSharedToken(token)` to prevent 401 unauthenticated errors when switching controllers.
- **Form Field Fallbacks**: `ServiceGig.fromJson` includes a safe fallback for `whatsIncluded` so legacy database entries display feature chips (`✓ Complete diagnostic & inspection`, `✓ Standard labor & fittings included`, `✓ 90-Day Workmanship Guarantee`).
- **Design System Tokens**: Mobile UI relies on `lib/core/theme/` and `lib/core/widgets/`. Light mode only (`themeMode: ThemeMode.light`). CTAs use radius 14 (`AppRadius.card`).
