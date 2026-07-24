# Handoff: ServLocal — Service Marketplace App (Client + Worker + Admin + Website)

## Overview
ServLocal is a US-market local-services marketplace (plumbers, electricians, cleaners…) with a **zero-commission model**: workers pay a $5/month flat subscription; clients pay workers **directly in cash**. This package contains the complete, finalized UI design for:
1. **Mobile app** (client side + worker side) — 37 screens
2. **Admin panel** (desktop web) — login + 7 sections
3. **Marketing website** (desktop landing page)

## About the Design Files ⚠️ READ FIRST
The HTML files in this bundle are **design references, NOT production code**. They are visual prototypes rendered as one long scrollable canvas showing every screen at once.

**How to read the app file correctly:**
- Each app screen is a `<figure id="screen-…">` element. Inside it there are TWO wrappers:
  - An **outer dark bezel div** (`width:412px; background:#0B0B12; border-radius:46px; padding:11px`) — this is a **decorative phone frame. DO NOT implement it.**
  - An **inner screen div** (`width:390px; border-radius:36px`) — **THIS is the actual screen design.** Everything inside it is authored at true 390px mobile scale (real font sizes, real padding).
- The first bar inside each screen ("9:41 📶 🔋") is a **mock iOS status bar — do not implement it**; the OS provides it.
- `<figcaption>` labels (letter badges like "A", "01", "N") are canvas annotations — not part of the UI.
- Navigation in the prototype uses `<a href="#screen-x">` anchor jumps. In the real app these are **route transitions** (see Navigation Map below).
- Avatars are initials-on-gradient placeholders; photos are hatched/gradient placeholder blocks — replace with real images/upload components.
- Emoji used as icons (🔧⚡🧹 etc.) should become a proper icon set in production (category icons, nav icons), except where emoji is intentional copy (👋 in greetings).

**Task**: recreate these screens in your target stack (React Native / Flutter / native) using its component patterns. Do not port the HTML/inline styles literally.

## Fidelity
**High-fidelity.** Colors, typography, spacing, radii, copy, and component states are final. Implement pixel-close at 390px design width, scaling fluidly to other device widths.

## Design Tokens

### Colors
- `--teal` Primary: **#0097A7** (buttons, links, active states, worker-brand)
- Teal dark (pressed/gradients): **#00838F**; light teal fill: `rgba(0,151,167,.08–.12)` with `rgba(0,151,167,.2–.35)` borders
- Text primary: **#1A1A2E**
- Text secondary: **#3A4254**; muted: **#6B7280**; faint/placeholder: **#9AA3B2**
- Background page: **#F5F7FA**; cards/surfaces: **#FFFFFF**; input bg: **#F8FAFC**
- Borders: **#EEF1F5** (cards), **#E6EAF0** (inputs), **#F0F2F5** (dividers)
- Success/Verified green: **#22C55E** (badges, confirmed chips, toggles ON)
- Warning/Pending yellow: **#F59E0B** (pending chips, stars)
- Error/Danger red: **#EF4444** (cancel, decline, overdue)
- Dark surface (bezel/admin sidebar): **#0B0B12** / **#1A1A2E**

### Typography
- Headings/buttons/numbers: **Poppins** (600/700/800)
- Body/UI text: **Inter** (400/500/600)
- Scale at 390px: page titles 18–22px · section headers 15–16px · card titles 14–15px · body 13–14px · captions/meta 11–12.5px · big stats 24px · price emphasis 16–24px teal
- Minimum body size 12px; button labels 15–16px/700

### Shape & Elevation
- Cards: radius **16–18px**, border 1px #EEF1F5, shadow `0 2px 8px rgba(16,24,40,.05)`
- Buttons/inputs: radius **11–14px**; pills/chips: **99px**
- Primary CTA shadow: `0 10px 24px -8px rgba(0,151,167,.5)`
- Inputs: 1.5px border #E6EAF0 on #F8FAFC; focus: teal border + `0 0 0 3px rgba(0,151,167,.08)` ring

### Spacing & Touch
- Screen padding: 16px horizontal; card padding 15–16px; card gap 12–14px; section gap 18–24px
- **All touch targets ≥ 44px** (buttons are 48–52px tall)

### Recurring Components
- **Primary button**: full-width, teal bg, white Poppins 700 15–16px, radius 14px, teal shadow
- **Secondary**: white bg, 1.5px teal border, teal text
- **Danger outline**: 1.5px #EF4444 border, red text
- **Status chips**: pill 99px, 11–12px 700 text — Confirmed = green tint bg `rgba(34,197,94,.12)` + #22C55E text; Pending = yellow tint + #F59E0B; Cancelled = red tint + #EF4444
- **Verified badge**: 🛡 Verified, green tint pill
- **Worker card**: avatar (radius 10–13px) · name + verified badge · ⭐ rating (count) · trade · distance · price teal 800 · Book Now / Message buttons · heart favourite toggle
- **Client bottom nav** (4 tabs): Home · Explore · Messages · Account — active = teal icon + label, inactive #9AA3B2
- **Worker bottom nav** (4 tabs): Home · Jobs · Earnings · Profile
- **Toggle switch**: 52×30px pill, ON = green (#22C55E) or teal, white 24px knob

## Screen Inventory (App — `ServLocal App (standalone).html`)
Each id below matches `<figure id="…">` in the file.

### Onboarding / Auth
- **A `screen-a` Splash/Welcome** — logo, tagline "Local services. Zero commission.", house line-art, CTAs: "Find a Pro" (filled) / "I'm a Service Pro" (outline), social proof footer
- **B `screen-b` Sign In** — Google + Apple social buttons, email/password, show-hide toggle, "Forgot password?", footer link to Create account
- **J `screen-j` Forgot Password** — email field, "Send Reset Link", back to sign-in
- **C `screen-c` Create Account (Step 1 of 2)** — name, email, phone (+1 US format), password, Terms toggle, Continue
- **O `screen-o` Verify Phone** — 6 OTP boxes (auto-advance), resend timer 0:42, Change number
- **E `screen-e` Create Account Step 2** — address + preferences, finish → Home

### Client Core
- **01 `screen-home` Home** — greeting header, search bar, teal promo banner ("Workers keep 100%…"), category grid (12), sections: Emergency 24/7, Available Now, Top Rated, Most Booked; bottom nav
- **S `screen-s` All Categories** — search, 4 groups (Home Repair 5, Home Care 4, Personal & Auto 2, Learning 1), rows with worker counts
- **02 `screen-02` Explore/Search Results** — search + filter icon, quick filter chips (Highest Rated | Nearest | Available Now | Price), worker result cards
- **03 `screen-03` Worker Profile** — cover + avatar, badges (Verified/BG Checked/Licensed/Insured), rating + jobs stats, About, Services with prices, portfolio before/after, reviews with photos, sticky bottom: Message (outline) + Book Now (filled)
- **04a/b/c `screen-04a/b/c` Booking Steps 1–3** — date + time slots → address + photo upload + issue description → summary with **cash payment note** + Confirm
- **D `screen-d` Booking Confirmed** — success state, ref #SL-2026-4891, worker card, what-happens-next
- **Z1 `screen-z1` Post a Job** — alternative flow: category, description, photos, budget, urgency → job goes to worker feeds
- **Z2 `screen-z2` Job Offers Received** — workers' offers on the posted job: price, time, message, Accept/View profile

### Client Messaging & Account
- **G `screen-g` Messages Inbox** — conversation list, unread dots, booking-context previews
- **05 `screen-05` Chat** — worker header (online, call icon), bubbles, **Custom Quote card** (service, price, ETA, Accept/Decline), **Appointment card** (date/time/address, Confirm), composer with image/voice/location
- **I `screen-i` Rate & Review Worker** — 5 stars, tag chips, written review, photo upload, Submit
- **06 `screen-06` Account** — profile header, menu: My Bookings, Favourites, Saved Addresses, Notifications, Help & Support, Become a Pro, Log out
- **P `screen-p` My Bookings** — tabs Upcoming (2) / Past (11); upcoming cards with status chip + View Details/Message; past with $ paid cash + Book Again/Leave Review
- **Q `screen-q` Booking Detail** — status header + ref, worker card w/ call+message, details, est. total ~$170 cash, map preview, Reschedule / Cancel (red outline), cancellation policy note
- **R `screen-r` Favourites (5)** — saved worker cards, filled hearts, Book Now
- **K `screen-k` Notifications** — grouped by Today/Earlier, booking/offer/promo types
- **T `screen-t` Help & Support** — quick actions, Report a Problem form (booking select, issue chips: No-show/Quality/Overcharge/Damage/Other, description, photo, Submit → feeds Admin Disputes), FAQ accordion, contact row

### Worker Side
- **07 `screen-workers` For Workers Landing** — hero "Keep 100% of Your Earnings. No Commissions.", 4 benefit cards, $5/mo pricing + FREE trial badge, comparison table (columns: ServLocal / **Commission apps** / **Lead-gen apps** — never name competitors)
- **08 `screen-08` Worker Registration** — name, email, phone, trade, service area; ID verification uploads (Gov ID + insurance)
- **08b `screen-payment` Choose Your Plan** — ServLocal Pro card ($5/mo, "First month FREE" badge, $0 today, 6 feature checkmarks, "No commission. Ever."), Stripe form (card/expiry/CVV/name, "Secured by Stripe"), CTA "Start My Free Month"
- **F `screen-f` Registration Success** — pending-verification state, timeline of review steps
- **09 `screen-wd` Worker Dashboard** — teal header (avatar MJ, Marcus Johnson, Master Plumber, Availability toggle, ⭐4.9·127), stats: $1,240 month / 8 jobs / 100% cash; Today's Jobs (Confirmed + Pending cards); weekly earnings bar chart ($485); quick actions 2×2 (Calendar, Messages·2, Reviews, Settings); worker nav
- **H `screen-h` Incoming Job Request** — new booking alert card: client, service, time, address, payout; **Accept / Decline**; 30-min response note
- **U `screen-u` Worker Jobs** — tabs Upcoming (3) / Pending (1) / Completed (24); job cards; pending has inline Accept/Decline
- **L `screen-l` Worker Job Detail** — full client info, address + directions CTA, issue description + photo, price breakdown; CTA "Complete Job & Log Earnings →"
- **N `screen-n` Complete Job** — mark-complete toggle, **amount charged editor** (visit fee $75 fixed + repair $95 editable = $170 total), cash-received confirm toggle, **rate the client** (stars + tags + private note), earnings preview banner; Submit → dashboard updates
- **M `screen-m` Earnings Detail** — weekly/monthly breakdown, transaction list per job
- **V `screen-v` Calendar/Availability** — week strip with job dots, working hours per weekday with toggles (Sun off), Block a date, vacation mode
- **W `screen-w` Services & Pricing** — visit fee editable ($75), service list with edit/delete, + Add Service inline form, Save
- **X `screen-x` My Subscription** — plan card (Active chip, next billing Jul 15 2026), payment method Visa ••••4242, billing history, subtle cancel link, ROI banner ("$5 is 0.4% of your $1,240 month")
- **Y `screen-y` Worker Profile Tab** — header + menu: Edit Public Profile, Services & Pricing, Calendar, Reviews, Subscription, Verification (Verified ✓), Notifications, Support, Log out

## Navigation Map (implement as routes, not anchors)
**Client:** Splash → Sign In ⇄ Create → Verify Phone → Step 2 → Home · Home → Explore → Worker Profile → Booking 1→2→3 → Confirmed → (later) Rate & Review · Home → Post a Job → Offers → Accept → Chat · Tabs: Home/Explore/Messages(→Chat)/Account(→Bookings, Favourites, Notifications, Help)
**Worker:** Splash "I'm a Service Pro" → Landing → Registration → Plan/Payment → Success → Dashboard · Incoming Request → Accept → Jobs → Job Detail → Complete Job → Dashboard (earnings updated) · Tabs: Home(Dashboard)/Jobs/Earnings/Profile(→Calendar, Services, Subscription)
**Dual rating loop:** client rates worker (I) ⇄ worker rates client (N).

## Interactions & Behavior
- Tabs switch inline (no page reload); active tab = teal underline/pill
- OTP auto-advances; resend disabled during countdown
- Availability/working-hour toggles animate knob 150–200ms ease
- Accept quote → chat inserts Appointment card; Confirm appointment → creates booking
- Complete Job: repair amount editable, total recomputes live; submit posts $170 to earnings + weekly chart
- Cancel Booking requires reason; free ≥2h before start
- Sticky CTAs: Worker Profile (Book Now), booking steps, Complete Job
- Press states: primary buttons darken to #00838F; cards scale .98 on tap

## State Management (minimum entities)
`User(client)` · `Worker(profile, services[], visitFee, availability, verificationStatus, subscription)` · `Booking(ref, status: pending|confirmed|completed|cancelled, amounts, cashConfirmed)` · `JobPost(+ Offers[])` · `Conversation/Message(+ quote/appointment card types)` · `Review(bidirectional)` · `Transaction` · `Notification` · `Dispute`

## Admin Panel (`ServLocal Admin (standalone).html`)
Desktop web app, dark sidebar (#1A1A2E) + light content. Login (+2FA step) → sections: Dashboard KPIs, Workers (verification queue + detail drawer with Gov ID/insurance previews, Approve/Reject with reason), Clients, Bookings, Categories (4 groups matching app), Disputes (fed by app's Report a Problem), Subscriptions/Revenue, Settings (General incl. $5 price + 30-day trial fields, Team roles: Super Admin/Support/Finance, Notification templates).

## Marketing Website (`ServLocal Website (standalone).html`)
Desktop landing: hero with phone mockups, how-it-works (both audiences), zero-commission pricing section, category showcase, testimonials, dual CTA (App Store/Play), footer. Same tokens as app.

## Assets
No external images — everything is CSS/emoji placeholders. Production needs: logo (teal house icon + wordmark), category icon set, empty-state illustrations, map SDK, real photos. Fonts: Google Fonts — Poppins (600–800), Inter (400–600).

## Files
- `ServLocal App (standalone).html` — all 37 app screens (source of truth for mobile)
- `ServLocal Admin (standalone).html` — admin panel
- `ServLocal Website (standalone).html` — marketing site
Open in any browser. Remember: bezel + status bar + figcaption = presentation chrome, not UI.
