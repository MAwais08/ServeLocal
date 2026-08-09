# Security

This documents the backend's actual current security posture — what's enforced, what's deliberately deferred, and what's a genuine gap. It supplements, and in one important place corrects, the "Known, accepted gaps" list in the root `CLAUDE.md`.

## Authentication

Four auth methods feed the same JWT issuance path — see [architecture.md](architecture.md#auth-methods) for the full list (password, Google Sign-In, Firebase phone auth, legacy Twilio OTP).

- **Passwords**: bcrypt (`bcryptjs`), 10 salt rounds. Social sign-in accounts (`googleAuth`) are created with `passwordHash: ''`; an empty string is not a valid bcrypt hash, so `bcrypt.compare` against it can't match any password — a social-only account can't be password-logged-into by design, not by an extra check.
- **JWT**: `HS256` via `jsonwebtoken`, one shared `JWT_SECRET`, default 7-day expiry (`JWT_EXPIRES_IN` env, `backend/src/config/env.ts`). Payload is `{ userId, role }` — nothing else, no session/jti, so **there is no server-side revocation list**: a token is valid until it naturally expires no matter what happens to the account afterward.
- **`requireAuth`** (`middleware/auth.ts`) only verifies the JWT signature/expiry. It does not re-check the database — an account's current `suspended` flag or subscription status is enforced only by the specific endpoints that choose to check it (login, search/profile visibility, gig creation), never generically by the auth middleware itself.

## Admin auth

### Admin role is currently unreachable

`middleware/adminAuth.ts` gates every `/api/admin/*` route on `req.user?.role === 'ADMIN'`. But `role` is never read from the database — it's synthesized at signup/login time as literally `'CLIENT'` or `'WORKER'` depending on which table matched (see [architecture.md](architecture.md#account-model-client--worker-not-a-unified-user)). There is no `Admin` table, no admin flag on `Client`/`Worker`, and no email allowlist anywhere in the codebase that would ever produce `role: 'ADMIN'`.

This was verified directly, not inferred: `backend/tests/admin.test.ts`'s `createAdminAndToken()` helper signs up and logs in a normal client (`prisma.client.update({ where: { email: adminEmail }, data: {} })` is a no-op) and uses that token against `GET /api/admin/workers/verifications`. Running it —

```
npx jest tests/admin.test.ts -t "lists worker profiles for an admin"
```

— fails with `Expected: 200, Received: 403`. All 59 other admin tests in that file are skipped by the `-t` filter but follow the identical pattern, so the whole admin test suite is presently broken by this gap, and the root `CLAUDE.md`'s "241 passing" test count is stale (it predates the `Client`/`Worker` table split that removed the only implicit path to an admin role). Do not assume the admin backend (worker verification, user management, categories, revenue — see [phases.md](phases.md)) is exercised by CI in its current state.

**Practical implication**: the only way to obtain a working admin JWT today is to hand-craft one — e.g. `signToken({ userId: <some Client or Worker id>, role: 'ADMIN' })` run manually against the real `JWT_SECRET` — there is no signup flow, seed script, or endpoint that does this for you. If admin access is needed, that's a real product/ops gap to close (an admin table or role flag, or at minimum a seed script), not just a doc fix.

### Once you do have an admin token
No 2FA, no separate login endpoint — it's the same JWT issued by `/api/auth/login`, just with (currently unreachable) `role: 'ADMIN'`. Same JWT-staleness caveat as above: a revoked admin's token stays valid until its natural 7-day expiry.

## Suspension

`Client.suspended` / `Worker.suspended` block future logins (checked in `login`, after password verification, 403) and — for workers — hide them from public search/profile via the `subscriptionStatus`-visibility gate. Suspension does **not**:
- Revoke an already-issued JWT (same accepted-risk shape as the admin-JWT-staleness gap above — a suspended user with a still-valid token keeps working until it expires).
- Touch existing bookings, reviews, or favourites.
- Gate chat — a suspended user or lapsed-subscription worker can keep messaging until their token naturally expires.

## Known TOCTOU races (accepted, not yet fixed)

Two spots do a `findFirst`-then-`update` (or check-then-write) outside a single atomic operation:

- **`validatePasswordResetCode`** (`services/password-reset.service.ts`): `findFirst({ used: false, ... })` and `update({ used: true })` are separate calls. Two concurrent `confirmPasswordReset` requests with the same still-valid code could both pass the check before either applies the update — a double-consume race.
- **`confirmAppointment`** (`controllers/appointments.controller.ts`): checks `appointmentRequest.status !== 'PENDING'` and a separate `findFirst` for an already-confirmed sibling *before* the transaction that actually confirms it and creates the `Booking`. No DB-level unique constraint limits a `JobOffer` to one `Booking`, so two concurrent confirms (double-click, or two pending requests on the same offer) could each create one.

Same shape as this project's other read-then-write races; neither has a reported production incident, both are deliberately deferred rather than silently broken.

## Transport / request-layer hardening — largely absent

Checked directly against `backend/package.json` and `app.ts`:
- **CORS**: `app.use(cors())` with no options — reflects/allows any origin. There is no allowlist.
- **No `helmet`** (or equivalent) — no `Content-Security-Policy`, `X-Frame-Options`, etc.
- **No rate limiting** (`express-rate-limit` or similar isn't a dependency) — login, OTP send/verify, and password-reset-request are all unthrottled. OTP/reset codes are 6-digit numeric with a 5-minute TTL (`otp.service.ts` / `password-reset.service.ts`) and no attempt cap, so they're brute-forceable within their TTL window given enough request volume.
- **File uploads**: `multer({ storage: memoryStorage(), limits: { fileSize } })` on avatar/gig-photo/chat-image (5 MB) and worker verification docs (10 MB) — but **no `fileFilter`/mimetype check** on any of the four upload routes (`users`, `gigs`, `chat`, `workers`). Anything under the size cap is accepted and forwarded to Cloudinary as-is; content-type validation, if any, would have to happen at Cloudinary's end.

None of this is exploited by a documented incident — it's a straight read of what's wired up today, useful before this API is exposed beyond trusted mobile clients on an internal network.

## What's handled correctly

- **Stripe webhook**: signature-verified via `stripeService.constructWebhookEvent(req.body, signature)` against `stripe-signature`, using the raw (unparsed) body registered before `express.json()` — the standard, correct pattern. The webhook is the sole writer of `Worker.subscriptionStatus`; no client-facing endpoint can set it directly.
- **Firebase phone auth / Google Sign-In**: both verify tokens server-side (Firebase Admin SDK `verifyIdToken`, Google `OAuth2Client.verifyIdToken` or the userinfo endpoint) rather than trusting client-asserted identity.
- **Zod validation**: every controller validates `req.body` before touching the database (see [errorhandling.md](errorhandling.md)).
- **Categories are never hard-deleted** — admins can only set `Category.active = false`, avoiding FK orphaning of `Worker.categoryId`.

## Deferred by design (from the root `CLAUDE.md`, still accurate)

- No Apple Sign-In (Google Sign-In *is* implemented — see [architecture.md](architecture.md); the `CLAUDE.md` line claiming neither is implemented is stale for the Google half).
- Worker verification has no background-check integration and no intermediate "In Review" status beyond `PENDING`.
- `InvoiceStatus` has no `REFUNDED` value and no webhook handles refund events — refunds aren't tracked.
- No real-time/WebSocket layer — chat is REST/polling only, so there's no server-push surface to secure yet either.
