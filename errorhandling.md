# Error Handling

## Backend

### The `asyncHandler` wrapper

Express 4 never forwards a rejected promise from an async handler to error-handling middleware — without help, a thrown/rejected error inside a route handler just hangs the response until the client times out. Every route is wrapped in `asyncHandler` (`backend/src/middleware/asyncHandler.ts`):

```ts
export function asyncHandler<Req extends Request = Request>(
  controller: AsyncController<Req>
): RequestHandler {
  return (req, res, next: NextFunction) => {
    controller(req as Req, res).catch(next);
  };
}
```

This is applied at every route registration, e.g. `authRouter.post('/signup', asyncHandler(signup))` — there is no controller in the codebase that's registered without it.

### Terminal error handler

`backend/src/app.ts` registers one catch-all as the *last* middleware, with all four Express error-middleware parameters so Express recognizes it as such:

```ts
app.use((err: unknown, _req: Request, res: Response, _next: NextFunction) => {
  console.error(err);
  if (res.headersSent) return;
  res.status(500).json({ error: 'Internal server error' });
});
```

Anything an `asyncHandler`-wrapped controller throws (or a Prisma call rejects with) lands here as a generic `500`. The `headersSent` check exists because a controller can theoretically write a partial response before throwing; this handler avoids a second `res.status()` call crashing the process in that case.

### Request validation — Zod, inline, per-controller

Every controller validates `req.body` with a Zod schema defined at the top of its own file (not a shared `validators/` module — `validators/auth.validators.ts` is a legacy exception from the earliest slice, not a pattern to extend). The repeated shape, verbatim across `auth`, `bookings`, `jobPosts`, and every other controller:

```ts
const parseResult = someSchema.safeParse(req.body);
if (!parseResult.success) {
  res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
  return;
}
const { ...fields } = parseResult.data;
```

`error.flatten().fieldErrors` is the actual response shape clients parse — an object keyed by field name, each value an array of message strings (e.g. `{ email: ["Invalid email"] }`). The mobile `ApiClient` (below) has a specific unwrap path for exactly this shape.

### Known-error-code handling is manual, per call site

Prisma's typed errors aren't centrally translated — each controller that needs to turn a specific Postgres error into a specific HTTP status does it inline. Example, `signup` (`auth.controller.ts`):

```ts
} catch (error) {
  if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
    res.status(409).json({ error: 'An account with this email or phone number already exists' });
    return;
  }
  throw error; // falls through to the terminal 500 handler
}
```

If a new controller needs a Prisma constraint violation to produce something other than a generic `500`, it must catch and check `error.code` itself — there's no shared helper doing this.

### A side effect that's allowed to fail silently

`signup` creates the `Client`/`Worker` row first, then best-effort sends the OTP:

```ts
try {
  await requestOtp(phone);
} catch (otpError) {
  console.warn('Failed to send OTP during signup:', otpError);
}
```

This is a deliberate fix for what the root `CLAUDE.md` still describes as an open gap (an unguarded `requestOtp` call 500ing after the account was already durably created) — see [security.md](security.md) for how that gap's sibling races are tracked. But the fix trades one failure mode for another: **the client is never told the OTP failed to send.** `signup` still returns `201` with a token as if verification email/SMS delivery succeeded. If Twilio is down or misconfigured in production, the account exists, phone verification silently never arrives, and the only trace is a server-side `console.warn`. The user's only recovery path is the mobile app's "Resend code" action on the Verify Phone screen once they're already logged in.

### Tests hit the real database

`npm test` (Jest + Supertest) runs against the real Neon Postgres pointed to by `backend/.env`'s `DATABASE_URL` — there is no mocked/in-memory DB layer, so a test asserting on an error path (a 409 duplicate, a 404, a 403) is asserting on the actual Prisma/Postgres error surfaced through the chain above, not a stub. The only mocked external calls anywhere in the suite are Cloudinary uploads (`tests/avatar.test.ts`, `tests/chat.test.ts`) and the entire Stripe service (`tests/subscriptions.test.ts`) — everything else, including every error-path assertion, exercises real code.

> As of this writing, `backend/tests/admin.test.ts` is a confirmed-failing exception to "tests assert on real behavior" — its `createAdminAndToken()` helper can no longer actually produce an admin-role token (see [security.md](security.md#admin-role-is-currently-unreachable)), so every assertion expecting `200` from an admin-gated route currently fails with `403` instead.

## Mobile

### `ApiClient` / `ApiException`

`mobile/lib/services/api_client.dart` is the one HTTP boundary every service (`auth_service.dart`, `booking_service.dart`, `gig_service.dart`, etc.) calls through. Every verb method (`get`/`post`/`patch`/`delete`/`postMultipart`) follows the same shape:

```dart
try {
  final response = await http.get(url, headers: _headers);
  return _handleResponse(response);
} on SocketException {
  throw ApiException(statusCode: 0, message: 'Unable to connect to server...');
} on http.ClientException catch (e) {
  throw ApiException(statusCode: 0, message: e.message.isNotEmpty ? e.message : 'Network error');
}
```

`statusCode: 0` is the client's own convention for "never reached the server" (DNS/connect failure, client-side network exception) — it's not a real HTTP status, and callers checking `ApiException.statusCode` need to treat `0` as a distinct case from any server-returned code.

`_handleResponse` does the inverse of the backend's Zod shape above: on a non-2xx response it tries to extract a human-readable message, checking in order — a plain string `error`, the backend's `{ error: { field: [messages] } }` field-error map (takes the first key's first message, formatted as `"field: message"`), then a plain `message` string, falling back to `'API Error'`. The full decoded body is preserved on `ApiException.details` regardless, so a caller that wants the raw field-error map can still get it.

### No global error boundary

There's no app-wide error interceptor — each screen/controller (the 13 `ChangeNotifier`s in `state/app_state.dart`) is responsible for catching `ApiException` from its own service calls and surfacing it (typically into a `String? error` field the widget tree watches). A service call that isn't wrapped in try/catch by its controller will propagate as an unhandled `Future` error.
