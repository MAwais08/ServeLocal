# QA remaining checklist (staging, Railway)

Created 2026-11-01. Work one item at a time: test on the phone or admin panel, fix what breaks, add a regression test where logic changed, tick the box, commit and push on request.

Test accounts: `qa.client.1031@servlocal.test` and `qa.worker.1031@servlocal.test` (shared test password, ask the owner). Admin: `admin@servlocal.com` (TOTP from the admin row). Workflow notes are in `CLAUDE.md` (backend gotchas, `flutter run` against Railway, `validSlot()`).

## Already verified (do not repeat)

Signup + phone OTP, sign in/out, admin login + 2FA, worker approve/reject (email + push), booking book/accept/complete/cash/review, earnings, gig create/edit/validation, job post -> offer -> accept -> booking -> complete -> review, DB notifications.

## Recommended order (highest real-user risk first)

- [ ] 14. Worker subscription: Stripe checkout, portal, cancel, invoices (only `mock-trial` tested). Stripe work stays last per roadmap, but test the non-Stripe states earlier.
- [ ] 6. Chat: send text, send image, unread count, mark read
- [ ] 10. Cancel booking, reschedule (worker proposes new time, client accepts/declines)
- [ ] 5. Forgot password (reset code + email) and role picker / preferences screens

## Auth and account

- [x] 1. Forgot password (2026-11-01: screen now shows the Firebase reset link instead of a code that was never sent; backend `devCode` gated on `enableDevShortcuts`. Not tested: opening the real email link, needs a real mailbox.)
- [~] 2. Google Sign-In (2026-11-01: chooser, role picker, profile create, phone gate on restart and Sign out link done. Not tested: phone OTP completion (needs a free Firebase test number or a real number) and Google worker signup.)
- [x] 3. Change password, edit profile, avatar upload (2026-11-01: edit profile and photo did not save to the server before; now they do, email/phone are read-only. Not tested: change password for a Google-only account (no password), worker headline/bio persistence -> item 16.)
- [x] 4. Delete account (2026-11-02, staging: client delete via app UI verified. Not tested: worker delete (documents, Stripe, Firebase), Firebase user removal (throwaway had no Firebase identity), profile photo stays in Cloudinary.)
- [~] 5. Preferences and role picker screens (2026-11-02: role picker verified on the phone during Google signup. Preferences screen reviewed in code only, it is reachable just after the phone OTP: photo-upload failure is now reported; the dead client category card was removed (decision 2026-11-02). Not run on the phone: needs a third Firebase test number.)

## Client

- [x] 6. Chat: text, image (2026-11-03, staging, two phones: text both ways, unread badge, image send verified. Fixed: mark-read was never called, open chat never refreshed (now polls 4s, inbox 10s). Not tested: worker sending an image, Bookings filter tab, push for new messages.)
- [x] 7. Favourites: add and remove (2026-11-03, staging, OnePlus via flutter run: heart on profile adds (toast + DB row), Favourites screen lists it, heart there removes (DB row gone, empty state). Not tested: persistence after restart, favourite count on the Account tab, favouriting from the Explore/Home cards.)
- [x] 8. Saved addresses (2026-11-03, staging, OnePlus via flutter run: add, auto-default, second address, set default, edit, delete the default (other becomes default) all verified. Fixed: the empty-form and save-failure messages were toasts hidden behind the bottom sheet, now shown inline in the sheet. Not tested: Use live location button, the booking flow pre-filling the default address, delete has no confirmation prompt.)
- [x] 9. Notifications screen (2026-11-03, staging, OnePlus via flutter run: list, Mark all read verified in DB. Fixed: tapping a notification did nothing (never marked read) and unread rows were barely distinguishable; now tap marks read and unread rows are tinted. Not done/tested: tapping does not open the booking or chat, there is no Clear UI although the backend has DELETE /notifications, push while the app is open.)
- [~] 10. Cancel booking, reschedule (2026-11-03, staging, OnePlus via flutter run, worker side via API: client cancel (DB CANCELLED/CLIENT, worker notified), worker proposes new time -> client sees it, accepts -> ACCEPTED with the new time verified. Fixed: cancel had no confirmation (one tap cancelled), proposed time was shown in the phone zone instead of the worker zone. Not tested: client declines a proposal, the worker app UI for propose/decline/cancel (Pixel offline), cancelling a confirmed booking.)
- [x] 11. Disputes / support report (2026-11-03, staging, OnePlus via flutter run: no-booking validation (red toast), booking picker, issue chip, submit -> "Report sent", form resets, DB row D-001 QUALITY/OPEN/MEDIUM verified. Not tested: short-description validation, admin Disputes list/resolve (item 21), client/worker notification on dispute, FAQ wording.)
- [x] 12. Settings toggles, language, currency, dark mode (2026-11-03, staging, OnePlus: the 5 notification toggles were local widget state (reset on leaving, did nothing) and Language/Currency only changed a label (app is English, USD-only), so all three were removed along with their screens, routes and the Language test. Appearance kept: Dark does not persist across restarts and barely re-skins (screen says so) -> item 25. Not built: a real per-user notification-preference setting (no backend field). 174 mobile tests pass, analyze clean.)
- [x] 13. Explore filters and search (2026-11-03, staging, OnePlus via flutter run, 2 QA gigs inserted by DB (`QA Leak Repair` Plumbing $80 same day, `QA Outlet Install` Electrical $300): list, text search, category filter (1 result), Reset, availability switch verified. Fixed: header chips (Leak Repair, Drain Cleaning, ...) were plumbing-only and shown for every trade -> removed; "Distance Radius" filter did nothing (gigs have no distance) -> removed; filter categories were hardcoded (incl. "Tutoring", missing "Pest Control") -> now from `GET /api/categories`; title truncated ("Filter Profession...") -> fixed; "Same day" turnaround now counts as available today. Not tested: price slider, deep link from Home category tile, favourite heart on cards. Availability is still a guess from the free-text turnaround, not real worker schedule. The 2 QA gigs stay on staging and show on Home.)

## Worker

- [~] 14. Subscription, non-Stripe states (2026-11-03, staging, OnePlus as QA worker: Trial and Inactive views, mock-trial "Skip payment" -> Trial with next billing date, Cancel confirm dialog, cancel with no Stripe sub -> red "No active subscription to cancel". Fixed: cancel dialog said "drop to the free tier" but there is no free tier (lapsed worker is hidden from search) -> copy corrected. Not tested (Stripe, kept for the end): real checkout, webhook-driven ACTIVE/PAST_DUE/CANCELLED, portal "Update", invoices list, real cancel-at-period-end. Note: "Payment method: Added on Stripe's secure page" also shows while Inactive.)
- [x] 15. Calendar: blocked dates, vacation mode, working hours edit (2026-11-03, staging, OnePlus as QA worker: vacation on/off (DB true/false), block and unblock Nov 11 (DB row appears/disappears), close Wednesday and save (DB row isOpen=false). Fixed: with no saved rows the calendar showed Sat 10-16 open but booking validation treated Saturday as closed -> one shared default (`FALLBACK_WORKING_HOURS`, Sat 10-16), regression test in `booking-timezone.test.ts`. Not tested: a client actually blocked from booking a blocked/vacation/closed day in the app, the week strip job dots, editing the times themselves.)
- [x] 16. Edit public profile; re-upload ID/insurance after a rejection (2026-11-03, staging deployed, OnePlus as QA worker: bio saved on the server (DB row verified), name validation blocks digits (QA name restored via DB afterwards); Verification screen in REJECTED state shows status and a disabled Submit until both documents are picked. Not tested: picking and uploading documents on the phone (photo picker exposes the phone's personal gallery; the submit flow has a widget test), and the screen does not show the rejection reason (it lives only in the notification and audit log). Earlier note: found that headline and bio were saved to a local object only, never to the server, while the app said "Public profile updated", so clients never saw the bio. Fixed in code: `PATCH /api/users/me` now takes worker `trade` (headline, 2-60) and `bio` (max 1000) and `GET`/`PATCH` return `bio`; mobile sends and reloads them; test added in `users.test.ts`; 174 mobile tests pass. NOT yet tested on the phone: needs the backend change deployed to staging (push Develop). Still to do: ID/insurance re-upload after a rejection.)
- [x] 17. Decline booking; "Suggest another time" (2026-11-03, staging, OnePlus as QA worker, 2 PENDING bookings inserted by DB: decline -> DB CANCELLED/WORKER; Reschedule proposal -> DB proposedAt set. Fixed: (a) Decline had no confirmation -> dialog added; (b) Accept and Decline swallowed server errors and still showed success locally -> now revert to pending and show the server message (accept/decline return bool); (c) the Reschedule picker sent the slot in the phone's zone, so a 1 PM pick was rejected "outside working hours" for a Central worker -> slot converted with the booking's zone offset (`Booking.zoneOffsetMinutes`). Tests added for (b), (c). Not tested: client side seeing the worker's decline/proposal notification, a refused accept on the phone, DST edge (offset is the booking's date, not the proposed date), picker offering 8 AM slots outside working hours.)
- [x] 18. Start Job (`IN_PROGRESS`) (2026-11-03, staging, OnePlus as QA worker: Start Job far before the time -> red "Cannot start job earlier than 1 hour before scheduled time", status stays ACCEPTED; booking moved to now+30min by DB -> Start Job -> DB IN_PROGRESS, header "In Progress", button becomes "Complete Job & Log Earnings". Fixed: Start Job was reachable only from the dashboard's "Today's jobs"; the Jobs list jumped straight to Complete -> confirmed cards now show "Start Job" (opens the detail screen), in-progress cards show "Complete Job". CLAUDE.md line saying there is no backend endpoint for IN_PROGRESS is stale (`POST` start exists). Not tested: client app seeing "In Progress", completing from the in-progress state, a worker who never taps Start (Complete still works from ACCEPTED).)
- [ ] 19. Own gigs: pause, activate, delete

## Admin

- [ ] 20. Suspend/unsuspend user; category add, edit, hide
- [ ] 21. Resolve a dispute; team/invite
- [ ] 22. Layout at mobile width

## Cross-cutting

- [ ] 23. Push with the app closed (tap opens the right screen)
- [ ] 24. iOS: register the iOS app in Firebase (`firebase_options.dart` iOS block is fabricated)
- [ ] 25. Dark mode on every screen
- [ ] 26. Firebase migration of existing accounts (`backend/scripts/firebase-user-migration.ts`)

## Config and housekeeping

- [ ] Railway env: confirm `SMTP_HOST/PORT/USER/PASS` and `FIREBASE_SERVICE_ACCOUNT_KEY` are set
- [ ] Rotate the shared staging passwords and DB URLs before production
- [ ] Separate test database so `npm test` stops writing into staging
- [ ] Play Store (Phase 8, skipped for now): upload keystore, remove `usesCleartextTraffic`, privacy/legal
- [ ] Small bugs: Urdu `serviceArea` on old worker rows, blank "·" under Date & Time on the Review screen, review the "Hired Pro" label wording
- [ ] Stripe end-to-end (last, as agreed)
