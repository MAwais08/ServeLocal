# Core Booking/Negotiation Flow Fix — Design

**Status:** Approved, ready for implementation planning.

## Goal

Fix the flow the developer described as feeling unprofessional: gigs and job-marketplace jobs both end up as a `Booking`, but there is no way today for a client and worker to negotiate a price — for a gig or a job — and have that negotiated price become the real booking. The chat UI for "Send a quote" / "Propose appointment" exists visually but is 100% local mock, never touching the network. Separately, the job-marketplace flow has a genuine data-integrity bug: accepting a `JobOffer` creates a `Booking`, and later confirming an `AppointmentRequest` for the same job creates a *second*, different `Booking` — there is no FK anywhere linking a `Booking` back to the `Gig`/`JobOffer`/`AppointmentRequest` it came from.

This design introduces one unified negotiation mechanism (`Quote`) used identically for gigs and job-marketplace jobs: either party can propose a price (optionally with a date/time), the other side accepts, declines, or counters, and accepting is the sole path that creates a `Booking`. This closes the duplicate-booking bug as a side effect of having exactly one creation path instead of two, and gives every `Booking` a traceable origin.

Confirmed via direct code audit (2026-08-10, this conversation) rather than assumed from docs — see the two research-agent reports in this session for full file:line citations backing every claim above.

## Non-Goals (explicitly out of scope for this phase)

- **Not removing `AppointmentRequest`** or its endpoints/tests. It becomes unused by new code (superseded by `Quote.proposedAt`) but the model, its endpoints, and `appointments.test.ts` are left alone and passing. Formal removal is deferred to a later cleanup phase once we've confirmed nothing else depends on it.
- **Not rewiring `messages_screen.dart`** (the conversation inbox list). Individual conversations (`chat_screen.dart`) go live in this phase since `Quote` lives inside a conversation; the inbox list stays mock and is explicitly Phase 2 scope (agreed with the developer).
- **No dedicated "counter-offer" UI or endpoint** — countering is just sending another `Quote` in the same conversation, which auto-supersedes the pending one. One composer, one endpoint, for propose/counter both.
- **No push notifications** — matches the existing REST/polling precedent for chat.
- **No expiry/timeout on a `PENDING` quote** — matches `JobPost`'s existing no-auto-expiry precedent; parties resolve it manually.
- **No redesign of the existing direct-booking wizard** (`booking_time_screen` → `booking_details_screen` → `booking_confirm_screen`) for booking a gig at its listed price with no negotiation — that flow keeps working as-is; this phase only adds a `gigId` stamp on the resulting `Booking` for traceability.
- **Not touching** worker verification, subscription management, the messages inbox, or the admin-role-unreachable gap — all separately scoped in the agreed 5-phase roadmap (Phases 2, 5).

## Data Model

```prisma
enum QuoteSenderRole {
  CLIENT
  WORKER
}

enum QuoteStatus {
  PENDING
  ACCEPTED
  DECLINED
  SUPERSEDED
}

model Quote {
  id             String          @id @default(uuid())
  conversationId String
  conversation   Conversation    @relation(fields: [conversationId], references: [id], onDelete: Cascade)
  gigId          String?
  gig            Gig?            @relation(fields: [gigId], references: [id])
  jobPostId      String?
  jobPost        JobPost?        @relation(fields: [jobPostId], references: [id])
  senderRole     QuoteSenderRole
  senderId       String          // Client.id or Worker.id per senderRole -- match Message's existing sender-identification convention exactly, don't invent a new one
  price          Decimal         @db.Decimal(10, 2)
  proposedAt     DateTime?       // optional date/time proposal, replaces AppointmentRequest's role for new code
  message        String?
  status         QuoteStatus     @default(PENDING)
  createdAt      DateTime        @default(now())
  updatedAt      DateTime        @updatedAt

  messages Message[]
  booking  Booking?

  @@map("quotes")
}
```

`Booking` gains traceability columns (all nullable — existing direct-booking rows are unaffected):

```prisma
model Booking {
  // ...existing fields...
  gigId     String?
  gig       Gig?     @relation(fields: [gigId], references: [id])
  jobPostId String?
  jobPost   JobPost? @relation(fields: [jobPostId], references: [id])
  quoteId   String?  @unique   // enforces exactly one Booking per Quote at the DB level
  quote     Quote?   @relation(fields: [quoteId], references: [id])
}
```

`Message` gains one more nullable reference column, extending the existing "exactly one of these is set" rule:

```prisma
model Message {
  // ...existing content/imageUrl/jobOfferId/appointmentRequestId...
  quoteId String?
  quote   Quote?  @relation(fields: [quoteId], references: [id])
}
```

## Endpoints

| Endpoint | Who | Behavior |
|---|---|---|
| `POST /api/conversations/:id/quotes` | either participant in the conversation | Creates a `Quote` (`price`, `proposedAt?`, `message?`, `gigId?`, `jobPostId?`). If a `PENDING` quote already exists in this conversation, it flips to `SUPERSEDED` first — this is how countering works. Creates a linked `Message` with `quoteId` set (the quote card). |
| `POST /api/quotes/:id/decline` | the *recipient* of the quote (not the sender), quote must be `PENDING` | Sets `status: DECLINED`. Not terminal for the conversation — either party can send a fresh `Quote` afterward. |
| `POST /api/bookings` (extended) | the quote's recipient, quote must be `PENDING` | New optional `quoteId` field. When present: ignores any client-supplied `finalAmount`/`gigId`/`jobPostId` and derives them from the quote instead (server-authoritative); in one transaction, sets `quote.status = ACCEPTED` and creates the `Booking` with `quoteId` set. The `@unique` constraint on `Booking.quoteId` makes a second booking from the same quote impossible even under a race. Address/description/photos still come from the request body exactly as today (the confirm-details step collects these, pre-filled from the quote where applicable). |
| `POST /api/offers/:id/accept` (modified) | the job post's client, offer `PENDING` | No longer creates a `Booking`. Behavior otherwise unchanged (offer → `ACCEPTED`, others → `DECLINED`, post → `FILLED`), plus: gets-or-creates the client↔worker `Conversation` and creates an initial `Quote` in it (`senderRole: WORKER`, `senderId` = the worker, `price` = `offer.price`, `jobPostId` set, `status: PENDING`) with its own quote-card `Message`. The client accepts/counters this quote like any other from here on. |

## Access Control Summary

- Only a conversation's two participants can send/decline/accept quotes in it — same access pattern already enforced on the rest of chat.
- A quote's *sender* cannot accept their own quote (400) — only the recipient can.
- Admin stays blocked from conversations entirely, consistent with existing chat access rules.

## Mobile Impact

- `chat_screen.dart` must actually call the real (currently unused) `ChatService` instead of the mock `ChatController` — a hard prerequisite, since `Quote` lives inside a real `Conversation`.
- The existing "Send a quote" / "Propose appointment" composer actions collapse into one "Send a quote" action (price + optional date), calling `POST /conversations/:id/quotes`.
- Accepting a quote card navigates to a confirm-details step reusing the `booking_confirm_screen.dart` pattern (pre-filled with the quote's price/date), which on submit calls the extended `POST /bookings` with `quoteId` set.
- `job_offers_screen.dart`'s "Accept" action changes from directly booking to opening the conversation with the pre-loaded quote.
- The plain gig-booking wizard (book at listed price, no negotiation) is unchanged apart from now sending `gigId` in its existing `POST /bookings` call.

## Testing

New `backend/tests/quotes.test.ts` (Jest + Supertest against the real Neon test database, matching every other suite's convention): send quote, counter auto-supersedes prior pending quote, accept creates exactly one `Booking` with correct traceability fields, decline, sender-cannot-accept-own-quote (400), double-accept-race prevented by the unique constraint, `POST /api/offers/:id/accept` no longer creates a `Booking` directly but does create the conversation + initial quote.

`backend/tests/jobPosts.test.ts`'s existing offer-accept assertions need updating to match the new behavior (no direct `Booking`, instead a `Quote`) — an intentional, expected change, not a regression. `appointments.test.ts` is left untouched and passing.

## Implementation Shape

1. `Quote` model + `Booking`/`Message` schema additions (migration).
2. `POST /api/conversations/:id/quotes` + `POST /api/quotes/:id/decline`.
3. Extend `POST /api/bookings` to accept `quoteId` and derive fields from it atomically.
4. Modify `POST /api/offers/:id/accept` to stop creating a `Booking`, create the initial `Quote` instead.
5. Update `jobPosts.test.ts` assertions for the changed accept behavior; new `quotes.test.ts`.
6. Mobile: wire `chat_screen.dart` to the real `ChatService`; collapse quote/appointment composer actions into one; wire accept → confirm-details (adapted `booking_confirm_screen` pattern) → `POST /bookings` with `quoteId`; update `job_offers_screen.dart`'s accept action.
