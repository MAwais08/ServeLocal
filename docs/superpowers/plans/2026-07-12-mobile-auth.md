# Mobile Auth Flow Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the mobile app's `signed_out_placeholder` with a real client login/signup flow (Sign In, Create Account, Verify Phone, Location, Forgot Password, Reset Password), wired end-to-end against the real backend — extending the backend's signup endpoint to accept a phone number and adding new password-reset endpoints along the way.

**Architecture:** Backend: extend `POST /api/auth/signup` to accept/store `phone` and auto-trigger the existing OTP flow; add a `PasswordResetCode` model + two new endpoints mirroring the existing `OtpCode`/`otp.service.ts` pattern exactly. Mobile: a new `AuthRepository` (thin dio wrappers) feeding into Foundation's existing `AuthState`/`AuthNotifier` unchanged; six independent screens, each calling its own endpoint and using go_router's `extra` parameter (not a shared wizard notifier) to pass lightweight data between steps.

**Tech Stack:** Same as Foundation — backend: Express, Prisma, Zod, bcrypt, Jest+Supertest; mobile: Flutter, Riverpod (`flutter_riverpod`, no code generation), go_router, dio, flutter_secure_storage, mocktail (tests only). No new dependencies on either side.

Design spec: `docs/superpowers/specs/2026-07-12-mobile-auth-design.md`.

## Global Constraints

- Phone is validated with the existing E.164 regex: `/^\+[1-9]\d{1,14}$/` (already used by `sendOtp`/`verifyOtp` in `auth.controller.ts`).
- Password-reset codes are 6 digits, 5-minute expiry, generated the same way `otp.service.ts` generates OTP codes (`Math.floor(100000 + Math.random() * 900000).toString()`).
- Password-reset request always returns `200` regardless of whether the email exists (no account-existence leak).
- Password-reset delivery is **stubbed to `console.log`** — no email/SMS provider is introduced by this plan. This is a deliberate, documented deviation from the design prototype's "we emailed you a link" copy (see spec's Backend changes section) — the mobile flow has the user manually enter a code instead of tapping a link.
- No new Flutter packages — reuse `dio`, `flutter_riverpod`, `go_router`, `flutter_secure_storage`, `mocktail` exactly as Foundation configured them.
- Mobile session handling reuses Foundation's `AuthState`/`AuthNotifier` unchanged except for one addition (`signIn()` method in Task 4) — no new auth-flow-specific state class.
- Wizard data between signup steps travels via go_router's `extra` parameter, not a shared Riverpod notifier.
- Worker registration, OAuth (Google/Apple), and a visible Sign Out UI are explicitly out of scope for this plan (see spec).
- Testing is smoke-level on mobile (matches Foundation's bar): per-screen widget tests cover invalid-form, success, and server-error states — not exhaustive UI/visual testing. Backend testing is full coverage (real Neon DB, per project convention).

---

### Task 1: Backend — signup accepts and stores phone, auto-sends OTP

**Files:**
- Modify: `backend/src/validators/auth.validators.ts`
- Modify: `backend/src/controllers/auth.controller.ts:10-46` (the `signup` function)
- Modify: `backend/tests/auth.test.ts` (signup + login describe blocks)

**Interfaces:**
- Consumes: existing `requestOtp` from `../services/otp.service` (already imported in `auth.controller.ts`).
- Produces: `signupSchema` now includes `phone: string` (E.164). `signup`'s response shape is unchanged (`{ token, user: { id, email, fullName, phone, role } }` — `phone` added to the `user` object).

- [x] **Step 1: Write the failing tests**

Replace the entire contents of `backend/tests/auth.test.ts` with:

```typescript
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();

describe('POST /api/auth/signup', () => {
  afterEach(async () => {
    await prisma.user.deleteMany({
      where: { email: { in: ['signup-test@example.com', 'race-test@example.com', 'signup-dup-phone@example.com'] } },
    });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates a new user with a phone number and returns a token', async () => {
    const response = await request(app).post('/api/auth/signup').send({
      email: 'signup-test@example.com',
      password: 'supersecret123',
      fullName: 'Jenna Torres',
      phone: '+15555559001',
    });

    expect(response.status).toBe(201);
    expect(response.body.token).toEqual(expect.any(String));
    expect(response.body.user.email).toBe('signup-test@example.com');
    expect(response.body.user.phone).toBe('+15555559001');
    expect(response.body.user).not.toHaveProperty('passwordHash');

    const otp = await prisma.otpCode.findFirst({ where: { phone: '+15555559001' } });
    expect(otp).not.toBeNull();

    await prisma.otpCode.deleteMany({ where: { phone: '+15555559001' } });
  });

  it('rejects duplicate emails', async () => {
    await request(app).post('/api/auth/signup').send({
      email: 'signup-test@example.com',
      password: 'supersecret123',
      fullName: 'Jenna Torres',
      phone: '+15555559001',
    });

    const response = await request(app).post('/api/auth/signup').send({
      email: 'signup-test@example.com',
      password: 'anotherpassword',
      fullName: 'Someone Else',
      phone: '+15555559099',
    });

    expect(response.status).toBe(409);
    await prisma.otpCode.deleteMany({ where: { phone: { in: ['+15555559001', '+15555559099'] } } });
  });

  it('rejects duplicate phone numbers', async () => {
    await request(app).post('/api/auth/signup').send({
      email: 'signup-test@example.com',
      password: 'supersecret123',
      fullName: 'Jenna Torres',
      phone: '+15555559001',
    });

    const response = await request(app).post('/api/auth/signup').send({
      email: 'signup-dup-phone@example.com',
      password: 'anotherpassword',
      fullName: 'Someone Else',
      phone: '+15555559001',
    });

    expect(response.status).toBe(409);
    await prisma.otpCode.deleteMany({ where: { phone: '+15555559001' } });
  });

  it('rejects invalid input', async () => {
    const response = await request(app).post('/api/auth/signup').send({
      email: 'not-an-email',
      password: '123',
      fullName: '',
      phone: 'not-a-phone',
    });

    expect(response.status).toBe(400);
  });

  it('handles concurrent signup with same email (TOCTOU race)', async () => {
    const signupPayload = {
      email: 'race-test@example.com',
      password: 'supersecret123',
      fullName: 'Race Test User',
      phone: '+15555559098',
    };

    const responses = await Promise.all([
      request(app).post('/api/auth/signup').send(signupPayload),
      request(app).post('/api/auth/signup').send(signupPayload),
    ]);

    const statuses = responses.map(r => r.status).sort();
    expect(statuses).toEqual([201, 409]);

    await prisma.otpCode.deleteMany({ where: { phone: '+15555559098' } });
  });
});

describe('POST /api/auth/login', () => {
  beforeEach(async () => {
    await request(app).post('/api/auth/signup').send({
      email: 'login-test@example.com',
      password: 'supersecret123',
      fullName: 'Login Test',
      phone: '+15555559002',
    });
  });

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: 'login-test@example.com' } });
    await prisma.otpCode.deleteMany({ where: { phone: '+15555559002' } });
  });

  it('logs in with correct credentials', async () => {
    const response = await request(app).post('/api/auth/login').send({
      email: 'login-test@example.com',
      password: 'supersecret123',
    });

    expect(response.status).toBe(200);
    expect(response.body.token).toEqual(expect.any(String));
  });

  it('rejects incorrect password', async () => {
    const response = await request(app).post('/api/auth/login').send({
      email: 'login-test@example.com',
      password: 'wrongpassword',
    });

    expect(response.status).toBe(401);
  });

  it('rejects login for a suspended account', async () => {
    await prisma.user.update({ where: { email: 'login-test@example.com' }, data: { suspended: true } });

    const response = await request(app).post('/api/auth/login').send({
      email: 'login-test@example.com',
      password: 'supersecret123',
    });

    expect(response.status).toBe(403);
  });
});
```

- [x] **Step 2: Run tests to verify they fail**

Run: `cd backend && npx jest tests/auth.test.ts`
Expected: FAIL — `phone` is rejected as an unrecognized/missing field by the current `signupSchema` (Zod strips or 400s on the extra/missing key), so `response.body.user.phone` is `undefined` and the duplicate-phone test never gets a 409.

- [x] **Step 3: Extend the signup schema**

In `backend/src/validators/auth.validators.ts`, replace `signupSchema` with:

```typescript
export const signupSchema = z.object({
  email: z.string().email(),
  password: z.string().min(8, 'Password must be at least 8 characters'),
  fullName: z.string().min(2, 'Full name is required'),
  phone: z.string().regex(/^\+[1-9]\d{1,14}$/, 'Phone must be in E.164 format (e.g. +15555550123)'),
});
```

(`loginSchema` and the rest of the file are unchanged.)

- [x] **Step 4: Update the signup controller**

In `backend/src/controllers/auth.controller.ts`, replace the `signup` function (lines 10-46) with:

```typescript
export async function signup(req: Request, res: Response): Promise<void> {
  const parseResult = signupSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email, password, fullName, phone } = parseResult.data;

  const existingEmail = await prisma.user.findUnique({ where: { email } });
  if (existingEmail) {
    res.status(409).json({ error: 'An account with this email already exists' });
    return;
  }

  const existingPhone = await prisma.user.findUnique({ where: { phone } });
  if (existingPhone) {
    res.status(409).json({ error: 'An account with this phone number already exists' });
    return;
  }

  const passwordHash = await bcrypt.hash(password, 10);

  let user;
  try {
    user = await prisma.user.create({
      data: { email, passwordHash, fullName, phone },
    });
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'An account with this email or phone number already exists' });
      return;
    }
    throw error;
  }

  await requestOtp(phone);

  const token = signToken({ userId: user.id, role: user.role });

  res.status(201).json({
    token,
    user: { id: user.id, email: user.email, fullName: user.fullName, phone: user.phone, role: user.role },
  });
}
```

No new imports are needed — `requestOtp` is already imported at the top of the file (`import { requestOtp, confirmOtp } from '../services/otp.service';`).

- [x] **Step 5: Run tests to verify they pass**

Run: `cd backend && npx jest tests/auth.test.ts`
Expected: PASS — all signup and login tests green.

- [x] **Step 6: Run the full backend suite to check for regressions**

Run: `cd backend && npm test`
Expected: PASS — no other suite references `signup` with a payload missing `phone` (double check `tests/otp.test.ts` and any other file calling `POST /api/auth/signup` if this fails).

- [x] **Step 7: Commit**

```bash
git add backend/src/validators/auth.validators.ts backend/src/controllers/auth.controller.ts backend/tests/auth.test.ts
git commit -m "feat(backend): accept and store phone at signup, auto-send OTP"
```

---

### Task 2: Backend — password-reset request endpoint

**Files:**
- Modify: `backend/prisma/schema.prisma` (new `PasswordResetCode` model)
- Create: `backend/src/services/password-reset.service.ts`
- Modify: `backend/src/controllers/auth.controller.ts` (add `requestPasswordReset`)
- Modify: `backend/src/routes/auth.routes.ts`
- Create: `backend/tests/password-reset.test.ts`

**Interfaces:**
- Produces: `generatePasswordResetCode(email: string): Promise<void>` (service), `requestPasswordReset(req, res)` (controller), `POST /api/auth/password-reset/request`.
- Consumed by: Task 3's `confirmPasswordReset` (reads rows this creates).

- [x] **Step 1: Add the schema model**

In `backend/prisma/schema.prisma`, add (near the existing `OtpCode` model):

```prisma
model PasswordResetCode {
  id        String   @id @default(uuid())
  email     String
  code      String
  expiresAt DateTime
  used      Boolean  @default(false)
  createdAt DateTime @default(now())

  @@index([email])
  @@map("password_reset_codes")
}
```

- [x] **Step 2: Create the migration**

Run: `cd backend && npx prisma migrate dev --name add_password_reset_codes`
Expected: a new folder under `backend/prisma/migrations/` containing the `CREATE TABLE "password_reset_codes"` SQL, and `npx prisma generate` runs automatically as part of this command.

- [x] **Step 3: Write the failing test**

Create `backend/tests/password-reset.test.ts`:

```typescript
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();

describe('POST /api/auth/password-reset/request', () => {
  const email = 'reset-request-test@example.com';

  beforeEach(async () => {
    await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Reset Test',
      phone: '+15555559010',
    });
  });

  afterEach(async () => {
    await prisma.passwordResetCode.deleteMany({ where: { email } });
    await prisma.otpCode.deleteMany({ where: { phone: '+15555559010' } });
    await prisma.user.deleteMany({ where: { email } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates a reset code for an existing email and returns 200', async () => {
    const response = await request(app).post('/api/auth/password-reset/request').send({ email });

    expect(response.status).toBe(200);

    const reset = await prisma.passwordResetCode.findFirst({ where: { email } });
    expect(reset).not.toBeNull();
    expect(reset?.code).toHaveLength(6);
    expect(reset?.used).toBe(false);
  });

  it('returns 200 even when the email does not exist, without creating a code', async () => {
    const response = await request(app)
      .post('/api/auth/password-reset/request')
      .send({ email: 'no-such-account@example.com' });

    expect(response.status).toBe(200);

    const reset = await prisma.passwordResetCode.findFirst({ where: { email: 'no-such-account@example.com' } });
    expect(reset).toBeNull();
  });

  it('rejects an invalid email format', async () => {
    const response = await request(app).post('/api/auth/password-reset/request').send({ email: 'not-an-email' });
    expect(response.status).toBe(400);
  });
});
```

- [x] **Step 4: Run test to verify it fails**

Run: `cd backend && npx jest tests/password-reset.test.ts`
Expected: FAIL — `POST /api/auth/password-reset/request` doesn't exist yet (404).

- [x] **Step 5: Create the service**

Create `backend/src/services/password-reset.service.ts`:

```typescript
import { prisma } from '../lib/prisma';

const RESET_CODE_TTL_MINUTES = 5;

function generateCode(): string {
  return Math.floor(100000 + Math.random() * 900000).toString();
}

export async function generatePasswordResetCode(email: string): Promise<void> {
  const code = generateCode();
  const expiresAt = new Date(Date.now() + RESET_CODE_TTL_MINUTES * 60 * 1000);

  await prisma.passwordResetCode.create({ data: { email, code, expiresAt } });
  console.log(`[dev] Password reset code for ${email}: ${code}`);
}
```

- [x] **Step 6: Add the controller function**

In `backend/src/controllers/auth.controller.ts`, add this import near the top (alongside the existing `otp.service` import):

```typescript
import { generatePasswordResetCode } from '../services/password-reset.service';
```

Then add this function at the end of the file:

```typescript
const passwordResetRequestSchema = z.object({ email: z.string().email() });

export async function requestPasswordReset(req: Request, res: Response): Promise<void> {
  const parseResult = passwordResetRequestSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email } = parseResult.data;
  const user = await prisma.user.findUnique({ where: { email } });
  if (user) {
    await generatePasswordResetCode(email);
  }

  res.status(200).json({ message: 'If that email exists, a reset code has been sent' });
}
```

- [x] **Step 7: Wire the route**

In `backend/src/routes/auth.routes.ts`, replace the full file contents with:

```typescript
import { Router } from 'express';
import { asyncHandler } from '../middleware/asyncHandler';
import { signup, login, sendOtp, verifyOtp, requestPasswordReset } from '../controllers/auth.controller';

export const authRouter = Router();

authRouter.post('/signup', asyncHandler(signup));
authRouter.post('/login', asyncHandler(login));
authRouter.post('/otp/send', asyncHandler(sendOtp));
authRouter.post('/otp/verify', asyncHandler(verifyOtp));
authRouter.post('/password-reset/request', asyncHandler(requestPasswordReset));
```

- [x] **Step 8: Run test to verify it passes**

Run: `cd backend && npx jest tests/password-reset.test.ts`
Expected: PASS.

- [x] **Step 9: Commit**

```bash
git add backend/prisma/schema.prisma backend/prisma/migrations backend/src/services/password-reset.service.ts backend/src/controllers/auth.controller.ts backend/src/routes/auth.routes.ts backend/tests/password-reset.test.ts
git commit -m "feat(backend): add password-reset request endpoint"
```

---

### Task 3: Backend — password-reset confirm endpoint

**Files:**
- Create: `backend/src/services/password-reset.service.ts` (extend — same file as Task 2)
- Modify: `backend/src/controllers/auth.controller.ts` (add `confirmPasswordReset`)
- Modify: `backend/src/routes/auth.routes.ts`
- Modify: `backend/tests/password-reset.test.ts`

**Interfaces:**
- Consumes: `PasswordResetCode` rows created by Task 2's `generatePasswordResetCode`.
- Produces: `validatePasswordResetCode(email: string, code: string): Promise<boolean>` (service), `confirmPasswordReset(req, res)` (controller), `POST /api/auth/password-reset/confirm`.

- [x] **Step 1: Write the failing tests**

Append to `backend/tests/password-reset.test.ts` (after the existing `describe('POST /api/auth/password-reset/request', ...)` block, still inside the same file):

```typescript
describe('POST /api/auth/password-reset/confirm', () => {
  const email = 'reset-confirm-test@example.com';

  beforeEach(async () => {
    await request(app).post('/api/auth/signup').send({
      email,
      password: 'originalpassword',
      fullName: 'Reset Confirm Test',
      phone: '+15555559011',
    });
  });

  afterEach(async () => {
    await prisma.passwordResetCode.deleteMany({ where: { email } });
    await prisma.otpCode.deleteMany({ where: { phone: '+15555559011' } });
    await prisma.user.deleteMany({ where: { email } });
  });

  it('resets the password with a valid code and allows login with the new password', async () => {
    await request(app).post('/api/auth/password-reset/request').send({ email });
    const reset = await prisma.passwordResetCode.findFirst({ where: { email }, orderBy: { createdAt: 'desc' } });

    const confirmResponse = await request(app)
      .post('/api/auth/password-reset/confirm')
      .send({ email, code: reset!.code, newPassword: 'brandnewpassword123' });

    expect(confirmResponse.status).toBe(200);

    const loginResponse = await request(app)
      .post('/api/auth/login')
      .send({ email, password: 'brandnewpassword123' });

    expect(loginResponse.status).toBe(200);
  });

  it('rejects an incorrect code', async () => {
    await request(app).post('/api/auth/password-reset/request').send({ email });

    const response = await request(app)
      .post('/api/auth/password-reset/confirm')
      .send({ email, code: '000000', newPassword: 'brandnewpassword123' });

    expect(response.status).toBe(400);
  });

  it('rejects a code that has already been used', async () => {
    await request(app).post('/api/auth/password-reset/request').send({ email });
    const reset = await prisma.passwordResetCode.findFirst({ where: { email }, orderBy: { createdAt: 'desc' } });

    await request(app)
      .post('/api/auth/password-reset/confirm')
      .send({ email, code: reset!.code, newPassword: 'firstnewpassword123' });

    const secondAttempt = await request(app)
      .post('/api/auth/password-reset/confirm')
      .send({ email, code: reset!.code, newPassword: 'secondnewpassword123' });

    expect(secondAttempt.status).toBe(400);
  });

  it('rejects an expired code', async () => {
    await request(app).post('/api/auth/password-reset/request').send({ email });
    const reset = await prisma.passwordResetCode.findFirst({ where: { email }, orderBy: { createdAt: 'desc' } });
    await prisma.passwordResetCode.update({ where: { id: reset!.id }, data: { expiresAt: new Date(Date.now() - 1000) } });

    const response = await request(app)
      .post('/api/auth/password-reset/confirm')
      .send({ email, code: reset!.code, newPassword: 'brandnewpassword123' });

    expect(response.status).toBe(400);
  });
});
```

- [x] **Step 2: Run tests to verify they fail**

Run: `cd backend && npx jest tests/password-reset.test.ts`
Expected: the new `describe` block's tests FAIL — `POST /api/auth/password-reset/confirm` doesn't exist yet (404).

- [x] **Step 3: Extend the service**

Append to `backend/src/services/password-reset.service.ts`:

```typescript
export async function validatePasswordResetCode(email: string, code: string): Promise<boolean> {
  const reset = await prisma.passwordResetCode.findFirst({
    where: { email, code, used: false },
    orderBy: { createdAt: 'desc' },
  });

  if (!reset || reset.expiresAt < new Date()) {
    return false;
  }

  await prisma.passwordResetCode.update({ where: { id: reset.id }, data: { used: true } });
  return true;
}
```

- [x] **Step 4: Add the controller function**

In `backend/src/controllers/auth.controller.ts`, change the import added in Task 2 to:

```typescript
import { generatePasswordResetCode, validatePasswordResetCode } from '../services/password-reset.service';
```

Then add this function at the end of the file:

```typescript
const passwordResetConfirmSchema = z.object({
  email: z.string().email(),
  code: z.string().length(6),
  newPassword: z.string().min(8, 'Password must be at least 8 characters'),
});

export async function confirmPasswordReset(req: Request, res: Response): Promise<void> {
  const parseResult = passwordResetConfirmSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email, code, newPassword } = parseResult.data;
  const isValid = await validatePasswordResetCode(email, code);

  if (!isValid) {
    res.status(400).json({ error: 'Invalid or expired code' });
    return;
  }

  const passwordHash = await bcrypt.hash(newPassword, 10);
  await prisma.user.updateMany({ where: { email }, data: { passwordHash } });

  res.status(200).json({ message: 'Password updated' });
}
```

- [x] **Step 5: Wire the route**

In `backend/src/routes/auth.routes.ts`, replace the full file contents with:

```typescript
import { Router } from 'express';
import { asyncHandler } from '../middleware/asyncHandler';
import { signup, login, sendOtp, verifyOtp, requestPasswordReset, confirmPasswordReset } from '../controllers/auth.controller';

export const authRouter = Router();

authRouter.post('/signup', asyncHandler(signup));
authRouter.post('/login', asyncHandler(login));
authRouter.post('/otp/send', asyncHandler(sendOtp));
authRouter.post('/otp/verify', asyncHandler(verifyOtp));
authRouter.post('/password-reset/request', asyncHandler(requestPasswordReset));
authRouter.post('/password-reset/confirm', asyncHandler(confirmPasswordReset));
```

- [x] **Step 6: Run tests to verify they pass**

Run: `cd backend && npx jest tests/password-reset.test.ts`
Expected: PASS — all 7 tests (3 from Task 2 + 4 from this task) green.

- [x] **Step 7: Run the full backend suite**

Run: `cd backend && npm test`
Expected: PASS, no regressions.

- [x] **Step 8: Commit**

```bash
git add backend/src/services/password-reset.service.ts backend/src/controllers/auth.controller.ts backend/src/routes/auth.routes.ts backend/tests/password-reset.test.ts
git commit -m "feat(backend): add password-reset confirm endpoint"
```

---

### Task 4: Mobile — AuthNotifier.signIn() method

**Files:**
- Modify: `mobile/lib/features/auth/auth_state.dart`
- Modify: `mobile/test/features/auth/auth_state_test.dart`

**Interfaces:**
- Produces: `AuthNotifier.signIn(String token): Future<void>` — writes the token to `TokenStorage` and sets `state = AuthState(isChecking: false, token: token)`.
- Consumed by: Task 6 (Sign In screen) and Task 7 (Create Account screen).

- [x] **Step 1: Write the failing test**

Append to `mobile/test/features/auth/auth_state_test.dart`, inside the existing `main()` function (after the `signOut` test, before the closing `}`):

```dart
  test('signIn stores the token and updates state to logged in', () async {
    when(() => mockTokenStorage.writeToken('new-token')).thenAnswer((_) async {});

    await container.read(authNotifierProvider.notifier).signIn('new-token');

    final state = container.read(authNotifierProvider);
    expect(state.isChecking, isFalse);
    expect(state.token, 'new-token');
    expect(state.isLoggedIn, isTrue);
    verify(() => mockTokenStorage.writeToken('new-token')).called(1);
  });
```

- [x] **Step 2: Run test to verify it fails**

Run: `cd mobile && flutter test test/features/auth/auth_state_test.dart`
Expected: FAIL — `AuthNotifier` has no method `signIn`.

- [x] **Step 3: Add the method**

In `mobile/lib/features/auth/auth_state.dart`, add this method to the `AuthNotifier` class (after `checkStoredSession`, before `signOut`):

```dart
  Future<void> signIn(String token) async {
    final storage = ref.read(tokenStorageProvider);
    await storage.writeToken(token);
    state = AuthState(isChecking: false, token: token);
  }
```

- [x] **Step 4: Run test to verify it passes**

Run: `cd mobile && flutter test test/features/auth/auth_state_test.dart`
Expected: PASS — 5 tests (4 existing + 1 new).

- [x] **Step 5: Commit**

```bash
git add mobile/lib/features/auth/auth_state.dart mobile/test/features/auth/auth_state_test.dart
git commit -m "feat(mobile): add AuthNotifier.signIn()"
```

---

### Task 5: Mobile — AuthRepository

**Files:**
- Create: `mobile/lib/features/auth/auth_repository.dart`
- Create: `mobile/test/features/auth/auth_repository_test.dart`

**Interfaces:**
- Consumes: `apiClientProvider` (Task from Foundation, `mobile/lib/core/api/api_client.dart`).
- Produces: `class AuthResult { token, userId, email, fullName }`, `class AuthRepository` with methods `signIn`, `signUp`, `sendOtp`, `verifyOtp`, `requestPasswordReset`, `confirmPasswordReset`, `updateLocation`; `authRepositoryProvider`.
- Consumed by: Tasks 6-10 (all screens).

- [x] **Step 1: Write the failing tests**

Create `mobile/test/features/auth/auth_repository_test.dart`:

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/auth/auth_repository.dart';

class _StubHttpClientAdapter implements HttpClientAdapter {
  _StubHttpClientAdapter(this.statusCode, this.body);
  final int statusCode;
  final Map<String, dynamic> body;
  RequestOptions? capturedOptions;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    capturedOptions = options;
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Dio _dioWith(_StubHttpClientAdapter adapter) {
  return Dio(BaseOptions(baseUrl: 'http://example.com'))..httpClientAdapter = adapter;
}

void main() {
  group('signIn', () {
    test('posts to /auth/login and parses the result', () async {
      final adapter = _StubHttpClientAdapter(200, {
        'token': 'abc123',
        'user': {'id': 'user-1', 'email': 'jenna@example.com', 'fullName': 'Jenna Torres'},
      });
      final repository = AuthRepository(_dioWith(adapter));

      final result = await repository.signIn(email: 'jenna@example.com', password: 'hunter2');

      expect(result.token, 'abc123');
      expect(result.userId, 'user-1');
      expect(result.email, 'jenna@example.com');
      expect(result.fullName, 'Jenna Torres');
      expect(adapter.capturedOptions?.path, '/auth/login');
      expect(adapter.capturedOptions?.data, {'email': 'jenna@example.com', 'password': 'hunter2'});
    });
  });

  group('signUp', () {
    test('posts to /auth/signup with all fields', () async {
      final adapter = _StubHttpClientAdapter(201, {
        'token': 'abc123',
        'user': {'id': 'user-1', 'email': 'jenna@example.com', 'fullName': 'Jenna Torres'},
      });
      final repository = AuthRepository(_dioWith(adapter));

      final result = await repository.signUp(
        fullName: 'Jenna Torres',
        email: 'jenna@example.com',
        phone: '+15555550123',
        password: 'hunter2',
      );

      expect(result.token, 'abc123');
      expect(adapter.capturedOptions?.path, '/auth/signup');
      expect(adapter.capturedOptions?.data, {
        'fullName': 'Jenna Torres',
        'email': 'jenna@example.com',
        'phone': '+15555550123',
        'password': 'hunter2',
      });
    });
  });

  group('sendOtp', () {
    test('posts phone to /auth/otp/send', () async {
      final adapter = _StubHttpClientAdapter(200, {});
      final repository = AuthRepository(_dioWith(adapter));

      await repository.sendOtp('+15555550123');

      expect(adapter.capturedOptions?.path, '/auth/otp/send');
      expect(adapter.capturedOptions?.data, {'phone': '+15555550123'});
    });
  });

  group('verifyOtp', () {
    test('returns true on success', () async {
      final adapter = _StubHttpClientAdapter(200, {});
      final repository = AuthRepository(_dioWith(adapter));

      final result = await repository.verifyOtp(phone: '+15555550123', code: '123456');

      expect(result, isTrue);
      expect(adapter.capturedOptions?.path, '/auth/otp/verify');
    });

    test('returns false on a 400 (invalid/expired code)', () async {
      final adapter = _StubHttpClientAdapter(400, {'error': 'Invalid or expired code'});
      final repository = AuthRepository(_dioWith(adapter));

      final result = await repository.verifyOtp(phone: '+15555550123', code: '000000');

      expect(result, isFalse);
    });
  });

  group('requestPasswordReset', () {
    test('posts email to /auth/password-reset/request', () async {
      final adapter = _StubHttpClientAdapter(200, {});
      final repository = AuthRepository(_dioWith(adapter));

      await repository.requestPasswordReset('jenna@example.com');

      expect(adapter.capturedOptions?.path, '/auth/password-reset/request');
      expect(adapter.capturedOptions?.data, {'email': 'jenna@example.com'});
    });
  });

  group('confirmPasswordReset', () {
    test('returns true on success', () async {
      final adapter = _StubHttpClientAdapter(200, {});
      final repository = AuthRepository(_dioWith(adapter));

      final result = await repository.confirmPasswordReset(
        email: 'jenna@example.com',
        code: '123456',
        newPassword: 'newpassword123',
      );

      expect(result, isTrue);
      expect(adapter.capturedOptions?.path, '/auth/password-reset/confirm');
    });

    test('returns false on a 400 (invalid/expired code)', () async {
      final adapter = _StubHttpClientAdapter(400, {'error': 'Invalid or expired code'});
      final repository = AuthRepository(_dioWith(adapter));

      final result = await repository.confirmPasswordReset(
        email: 'jenna@example.com',
        code: '000000',
        newPassword: 'newpassword123',
      );

      expect(result, isFalse);
    });
  });

  group('updateLocation', () {
    test('patches /users/me with the location', () async {
      final adapter = _StubHttpClientAdapter(200, {});
      final repository = AuthRepository(_dioWith(adapter));

      await repository.updateLocation('San Francisco, CA');

      expect(adapter.capturedOptions?.path, '/users/me');
      expect(adapter.capturedOptions?.method, 'PATCH');
      expect(adapter.capturedOptions?.data, {'location': 'San Francisco, CA'});
    });
  });
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `cd mobile && flutter test test/features/auth/auth_repository_test.dart`
Expected: FAIL — `mobile/lib/features/auth/auth_repository.dart` doesn't exist yet.

- [x] **Step 3: Implement the repository**

Create `mobile/lib/features/auth/auth_repository.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/api/api_client.dart';

class AuthResult {
  const AuthResult({
    required this.token,
    required this.userId,
    required this.email,
    required this.fullName,
  });

  final String token;
  final String userId;
  final String email;
  final String fullName;

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>;
    return AuthResult(
      token: json['token'] as String,
      userId: user['id'] as String,
      email: user['email'] as String,
      fullName: user['fullName'] as String,
    );
  }
}

class AuthRepository {
  AuthRepository(this._dio);

  final Dio _dio;

  Future<AuthResult> signIn({required String email, required String password}) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'email': email, 'password': password},
    );
    return AuthResult.fromJson(response.data!);
  }

  Future<AuthResult> signUp({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/auth/signup',
      data: {'fullName': fullName, 'email': email, 'phone': phone, 'password': password},
    );
    return AuthResult.fromJson(response.data!);
  }

  Future<void> sendOtp(String phone) async {
    await _dio.post<void>('/auth/otp/send', data: {'phone': phone});
  }

  Future<bool> verifyOtp({required String phone, required String code}) async {
    try {
      await _dio.post<void>('/auth/otp/verify', data: {'phone': phone, 'code': code});
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 400) return false;
      rethrow;
    }
  }

  Future<void> requestPasswordReset(String email) async {
    await _dio.post<void>('/auth/password-reset/request', data: {'email': email});
  }

  Future<bool> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      await _dio.post<void>(
        '/auth/password-reset/confirm',
        data: {'email': email, 'code': code, 'newPassword': newPassword},
      );
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 400) return false;
      rethrow;
    }
  }

  Future<void> updateLocation(String location) async {
    await _dio.patch<void>('/users/me', data: {'location': location});
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(apiClientProvider));
});
```

- [x] **Step 4: Run test to verify it passes**

Run: `cd mobile && flutter test test/features/auth/auth_repository_test.dart`
Expected: PASS — 9 tests.

- [x] **Step 5: Commit**

```bash
git add mobile/lib/features/auth/auth_repository.dart mobile/test/features/auth/auth_repository_test.dart
git commit -m "feat(mobile): add AuthRepository"
```

---

### Task 6: Mobile — Sign In screen

**Files:**
- Create: `mobile/lib/features/auth/sign_in_screen.dart`
- Create: `mobile/test/features/auth/sign_in_screen_test.dart`

**Interfaces:**
- Consumes: `authRepositoryProvider.signIn()` (Task 5), `authNotifierProvider.notifier.signIn()` (Task 4).
- Produces: `class SignInScreen extends ConsumerStatefulWidget`. On success, does **not** call `context.go` itself — it only flips `AuthNotifier` state; the router's `redirect` (wired in Task 11) takes it to `/home`.

- [x] **Step 1: Write the failing tests**

Create `mobile/test/features/auth/sign_in_screen_test.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/auth_state.dart';
import 'package:mobile/features/auth/sign_in_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockTokenStorage extends Mock implements TokenStorage {}

Widget _wrap(List<Override> overrides) {
  final router = GoRouter(
    initialLocation: '/sign-in',
    routes: [
      GoRoute(path: '/sign-in', builder: (context, state) => const SignInScreen()),
      GoRoute(path: '/create-account', builder: (context, state) => const Text('create account stub')),
      GoRoute(path: '/forgot-password', builder: (context, state) => const Text('forgot password stub')),
    ],
  );
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  late MockAuthRepository mockAuthRepository;
  late MockTokenStorage mockTokenStorage;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    mockTokenStorage = MockTokenStorage();
  });

  testWidgets('shows validation errors and does not call the repository on empty submit', (tester) async {
    await tester.pumpWidget(_wrap([
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]));

    await tester.tap(find.byKey(const Key('sign_in_submit_button')));
    await tester.pump();

    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
    verifyNever(() => mockAuthRepository.signIn(email: any(named: 'email'), password: any(named: 'password')));
  });

  testWidgets('successful sign-in stores the token and flips auth state to logged in', (tester) async {
    when(() => mockAuthRepository.signIn(email: 'jenna@example.com', password: 'hunter2')).thenAnswer(
      (_) async => const AuthResult(token: 'abc123', userId: 'user-1', email: 'jenna@example.com', fullName: 'Jenna Torres'),
    );
    when(() => mockTokenStorage.writeToken('abc123')).thenAnswer((_) async {});

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/sign-in',
          routes: [GoRoute(path: '/sign-in', builder: (context, state) => const SignInScreen())],
        ),
      ),
    ));

    await tester.enterText(find.byKey(const Key('sign_in_email_field')), 'jenna@example.com');
    await tester.enterText(find.byKey(const Key('sign_in_password_field')), 'hunter2');
    await tester.tap(find.byKey(const Key('sign_in_submit_button')));
    await tester.pumpAndSettle();

    expect(container.read(authNotifierProvider).isLoggedIn, isTrue);
    expect(container.read(authNotifierProvider).token, 'abc123');
  });

  testWidgets('shows an error message on invalid credentials (401)', (tester) async {
    when(() => mockAuthRepository.signIn(email: 'jenna@example.com', password: 'wrongpass')).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/auth/login'),
        response: Response(requestOptions: RequestOptions(path: '/auth/login'), statusCode: 401),
      ),
    );

    await tester.pumpWidget(_wrap([
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]));

    await tester.enterText(find.byKey(const Key('sign_in_email_field')), 'jenna@example.com');
    await tester.enterText(find.byKey(const Key('sign_in_password_field')), 'wrongpass');
    await tester.tap(find.byKey(const Key('sign_in_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Incorrect email or password'), findsOneWidget);
  });

  testWidgets('tapping "Create account" navigates to /create-account', (tester) async {
    await tester.pumpWidget(_wrap([
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]));

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('create account stub'), findsOneWidget);
  });

  testWidgets('tapping "Forgot password?" navigates to /forgot-password', (tester) async {
    await tester.pumpWidget(_wrap([
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]));

    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    expect(find.text('forgot password stub'), findsOneWidget);
  });
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `cd mobile && flutter test test/features/auth/sign_in_screen_test.dart`
Expected: FAIL — `mobile/lib/features/auth/sign_in_screen.dart` doesn't exist yet.

- [x] **Step 3: Implement the screen**

Create `mobile/lib/features/auth/sign_in_screen.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/auth_state.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final result = await ref.read(authRepositoryProvider).signIn(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      await ref.read(authNotifierProvider.notifier).signIn(result.token);
    } on DioException catch (e) {
      setState(() {
        _errorMessage = e.response?.statusCode == 401
            ? 'Incorrect email or password'
            : 'Something went wrong. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 48),
                Text('Welcome back', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text('Sign in to book local pros', style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 24),
                TextFormField(
                  key: const Key('sign_in_email_field'),
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (value) => (value == null || !value.contains('@')) ? 'Enter a valid email' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('sign_in_password_field'),
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                  validator: (value) => (value == null || value.isEmpty) ? 'Password is required' : null,
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => context.go('/forgot-password'),
                    child: const Text('Forgot password?'),
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(_errorMessage!, style: const TextStyle(color: AppColors.error)),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('sign_in_submit_button'),
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Sign In'),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("New here? "),
                    TextButton(
                      onPressed: () => context.go('/create-account'),
                      child: const Text('Create account'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

- [x] **Step 4: Run test to verify it passes**

Run: `cd mobile && flutter test test/features/auth/sign_in_screen_test.dart`
Expected: PASS — 5 tests.

- [x] **Step 5: Commit**

```bash
git add mobile/lib/features/auth/sign_in_screen.dart mobile/test/features/auth/sign_in_screen_test.dart
git commit -m "feat(mobile): add Sign In screen"
```

---

### Task 7: Mobile — Create Account screen

**Files:**
- Create: `mobile/lib/features/auth/create_account_screen.dart`
- Create: `mobile/test/features/auth/create_account_screen_test.dart`

**Interfaces:**
- Consumes: `authRepositoryProvider.signUp()` (Task 5), `authNotifierProvider.notifier.signIn()` (Task 4).
- Produces: `class CreateAccountScreen extends ConsumerStatefulWidget`. On success: flips auth state, then explicitly `context.go('/verify-phone', extra: phone)`.
- Note: because the state flip and the explicit navigation happen in the same tick, the router's reactive redirect (Task 11) may very briefly evaluate before `context.go` runs, causing a possible one-frame flash toward `/home` before landing on `/verify-phone`. Documented, accepted trade-off — the final destination is always correct; not fixed in this plan.

- [x] **Step 1: Write the failing tests**

Create `mobile/test/features/auth/create_account_screen_test.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/auth_state.dart';
import 'package:mobile/features/auth/create_account_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockTokenStorage extends Mock implements TokenStorage {}

void main() {
  late MockAuthRepository mockAuthRepository;
  late MockTokenStorage mockTokenStorage;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    mockTokenStorage = MockTokenStorage();
  });

  Widget wrap(ProviderContainer container) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/create-account',
          routes: [
            GoRoute(path: '/create-account', builder: (context, state) => const CreateAccountScreen()),
            GoRoute(
              path: '/verify-phone',
              builder: (context, state) => Text('verify phone stub: ${state.extra}'),
            ),
          ],
        ),
      ),
    );
  }

  testWidgets('shows validation errors and does not call the repository on empty submit', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.tap(find.byKey(const Key('create_account_submit_button')));
    await tester.pump();

    expect(find.text('Full name is required'), findsOneWidget);
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Enter a valid phone number, e.g. +15555550123'), findsOneWidget);
    expect(find.text('Password must be at least 8 characters'), findsOneWidget);
    verifyNever(() => mockAuthRepository.signUp(
          fullName: any(named: 'fullName'),
          email: any(named: 'email'),
          phone: any(named: 'phone'),
          password: any(named: 'password'),
        ));
  });

  testWidgets('successful signup stores the token and navigates to /verify-phone with the phone', (tester) async {
    when(() => mockAuthRepository.signUp(
          fullName: 'Jenna Torres',
          email: 'jenna@example.com',
          phone: '+15555550123',
          password: 'hunter2hunter',
        )).thenAnswer(
      (_) async => const AuthResult(token: 'abc123', userId: 'user-1', email: 'jenna@example.com', fullName: 'Jenna Torres'),
    );
    when(() => mockTokenStorage.writeToken('abc123')).thenAnswer((_) async {});

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('create_account_full_name_field')), 'Jenna Torres');
    await tester.enterText(find.byKey(const Key('create_account_email_field')), 'jenna@example.com');
    await tester.enterText(find.byKey(const Key('create_account_phone_field')), '+15555550123');
    await tester.enterText(find.byKey(const Key('create_account_password_field')), 'hunter2hunter');
    await tester.tap(find.byKey(const Key('create_account_submit_button')));
    await tester.pumpAndSettle();

    expect(container.read(authNotifierProvider).isLoggedIn, isTrue);
    expect(find.text('verify phone stub: +15555550123'), findsOneWidget);
  });

  testWidgets('shows an error message on duplicate email/phone (409)', (tester) async {
    when(() => mockAuthRepository.signUp(
          fullName: any(named: 'fullName'),
          email: any(named: 'email'),
          phone: any(named: 'phone'),
          password: any(named: 'password'),
        )).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/auth/signup'),
        response: Response(requestOptions: RequestOptions(path: '/auth/signup'), statusCode: 409),
      ),
    );

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('create_account_full_name_field')), 'Jenna Torres');
    await tester.enterText(find.byKey(const Key('create_account_email_field')), 'jenna@example.com');
    await tester.enterText(find.byKey(const Key('create_account_phone_field')), '+15555550123');
    await tester.enterText(find.byKey(const Key('create_account_password_field')), 'hunter2hunter');
    await tester.tap(find.byKey(const Key('create_account_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('An account with this email or phone already exists'), findsOneWidget);
  });
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `cd mobile && flutter test test/features/auth/create_account_screen_test.dart`
Expected: FAIL — `mobile/lib/features/auth/create_account_screen.dart` doesn't exist yet.

- [x] **Step 3: Implement the screen**

Create `mobile/lib/features/auth/create_account_screen.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/auth_state.dart';

final _phoneRegex = RegExp(r'^\+[1-9]\d{1,14}$');

class CreateAccountScreen extends ConsumerStatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  ConsumerState<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends ConsumerState<CreateAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final phone = _phoneController.text.trim();

    try {
      final result = await ref.read(authRepositoryProvider).signUp(
            fullName: _fullNameController.text.trim(),
            email: _emailController.text.trim(),
            phone: phone,
            password: _passwordController.text,
          );
      await ref.read(authNotifierProvider.notifier).signIn(result.token);
      if (!mounted) return;
      context.go('/verify-phone', extra: phone);
    } on DioException catch (e) {
      setState(() {
        _errorMessage = e.response?.statusCode == 409
            ? 'An account with this email or phone already exists'
            : 'Something went wrong. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                Text('Create Account', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 24),
                TextFormField(
                  key: const Key('create_account_full_name_field'),
                  controller: _fullNameController,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                  validator: (value) =>
                      (value == null || value.trim().length < 2) ? 'Full name is required' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('create_account_email_field'),
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (value) => (value == null || !value.contains('@')) ? 'Enter a valid email' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('create_account_phone_field'),
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone Number', hintText: '+15555550123'),
                  validator: (value) => (value == null || !_phoneRegex.hasMatch(value.trim()))
                      ? 'Enter a valid phone number, e.g. +15555550123'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('create_account_password_field'),
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                  validator: (value) => (value == null || value.length < 8)
                      ? 'Password must be at least 8 characters'
                      : null,
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(_errorMessage!, style: const TextStyle(color: AppColors.error)),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('create_account_submit_button'),
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Continue'),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Already have an account? '),
                    TextButton(
                      onPressed: () => context.go('/sign-in'),
                      child: const Text('Sign in'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

- [x] **Step 4: Run test to verify it passes**

Run: `cd mobile && flutter test test/features/auth/create_account_screen_test.dart`
Expected: PASS — 3 tests.

- [x] **Step 5: Commit**

```bash
git add mobile/lib/features/auth/create_account_screen.dart mobile/test/features/auth/create_account_screen_test.dart
git commit -m "feat(mobile): add Create Account screen"
```

---

### Task 8: Mobile — Verify Phone screen

**Files:**
- Create: `mobile/lib/features/auth/verify_phone_screen.dart`
- Create: `mobile/test/features/auth/verify_phone_screen_test.dart`

**Interfaces:**
- Consumes: `authRepositoryProvider.sendOtp()`/`verifyOtp()` (Task 5). Reads the phone number via `GoRouterState.extra as String`.
- Produces: `class VerifyPhoneScreen extends ConsumerStatefulWidget`. "Verify" success or "Skip for now" both call `context.go('/location')`.

- [x] **Step 1: Write the failing tests**

Create `mobile/test/features/auth/verify_phone_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/verify_phone_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

Widget wrap(ProviderContainer container, {String phone = '+15555550123'}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/verify-phone',
        routes: [
          GoRoute(
            path: '/verify-phone',
            builder: (context, state) => const VerifyPhoneScreen(),
          ),
          GoRoute(path: '/location', builder: (context, state) => const Text('location stub')),
        ],
        redirect: (context, state) => null,
      ),
    ),
  );
}

void main() {
  late MockAuthRepository mockAuthRepository;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
  });

  testWidgets('tapping Verify with a correct code navigates to /location', (tester) async {
    when(() => mockAuthRepository.verifyOtp(phone: any(named: 'phone'), code: '123456'))
        .thenAnswer((_) async => true);

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('verify_phone_code_field')), '123456');
    await tester.tap(find.byKey(const Key('verify_phone_verify_button')));
    await tester.pumpAndSettle();

    expect(find.text('location stub'), findsOneWidget);
  });

  testWidgets('tapping Verify with a wrong code shows an error and stays on the screen', (tester) async {
    when(() => mockAuthRepository.verifyOtp(phone: any(named: 'phone'), code: '000000'))
        .thenAnswer((_) async => false);

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('verify_phone_code_field')), '000000');
    await tester.tap(find.byKey(const Key('verify_phone_verify_button')));
    await tester.pumpAndSettle();

    expect(find.text('Invalid or expired code'), findsOneWidget);
    expect(find.text('location stub'), findsNothing);
  });

  testWidgets('tapping Resend calls sendOtp again', (tester) async {
    when(() => mockAuthRepository.sendOtp(any())).thenAnswer((_) async {});

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.tap(find.byKey(const Key('verify_phone_resend_button')));
    await tester.pump();

    verify(() => mockAuthRepository.sendOtp('+15555550123')).called(1);
  });

  testWidgets('tapping Skip for now navigates to /location without calling verifyOtp', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.tap(find.byKey(const Key('verify_phone_skip_button')));
    await tester.pumpAndSettle();

    expect(find.text('location stub'), findsOneWidget);
    verifyNever(() => mockAuthRepository.verifyOtp(phone: any(named: 'phone'), code: any(named: 'code')));
  });
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `cd mobile && flutter test test/features/auth/verify_phone_screen_test.dart`
Expected: FAIL — `mobile/lib/features/auth/verify_phone_screen.dart` doesn't exist yet.

- [x] **Step 3: Implement the screen**

Create `mobile/lib/features/auth/verify_phone_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/features/auth/auth_repository.dart';

class VerifyPhoneScreen extends ConsumerStatefulWidget {
  const VerifyPhoneScreen({super.key});

  @override
  ConsumerState<VerifyPhoneScreen> createState() => _VerifyPhoneScreenState();
}

class _VerifyPhoneScreenState extends ConsumerState<VerifyPhoneScreen> {
  final _codeController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  String get _phone => GoRouterState.of(context).extra as String;

  Future<void> _verify() async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final isValid = await ref.read(authRepositoryProvider).verifyOtp(
          phone: _phone,
          code: _codeController.text.trim(),
        );

    if (!mounted) return;

    if (isValid) {
      context.go('/location');
    } else {
      setState(() {
        _errorMessage = 'Invalid or expired code';
        _isSubmitting = false;
      });
    }
  }

  Future<void> _resend() async {
    await ref.read(authRepositoryProvider).sendOtp(_phone);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 48),
              Text('Verify Phone', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text('We sent a code to $_phone', style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 24),
              TextFormField(
                key: const Key('verify_phone_code_field'),
                controller: _codeController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Verification Code'),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(_errorMessage!, style: const TextStyle(color: AppColors.error)),
              ],
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('verify_phone_verify_button'),
                onPressed: _isSubmitting ? null : _verify,
                child: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Verify'),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const Key('verify_phone_resend_button'),
                onPressed: _resend,
                child: const Text('Resend code'),
              ),
              TextButton(
                key: const Key('verify_phone_skip_button'),
                onPressed: () => context.go('/location'),
                child: const Text('Skip for now'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

- [x] **Step 4: Run test to verify it passes**

Run: `cd mobile && flutter test test/features/auth/verify_phone_screen_test.dart`
Expected: PASS — 4 tests.

- [x] **Step 5: Commit**

```bash
git add mobile/lib/features/auth/verify_phone_screen.dart mobile/test/features/auth/verify_phone_screen_test.dart
git commit -m "feat(mobile): add Verify Phone screen"
```

---

### Task 9: Mobile — Location screen

**Files:**
- Create: `mobile/lib/features/auth/location_screen.dart`
- Create: `mobile/test/features/auth/location_screen_test.dart`

**Interfaces:**
- Consumes: `authRepositoryProvider.updateLocation()` (Task 5).
- Produces: `class LocationScreen extends ConsumerStatefulWidget`. Submit success or "Skip for now" both call `context.go('/home')`.

- [x] **Step 1: Write the failing tests**

Create `mobile/test/features/auth/location_screen_test.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/location_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

Widget wrap(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/location',
        routes: [
          GoRoute(path: '/location', builder: (context, state) => const LocationScreen()),
          GoRoute(path: '/home', builder: (context, state) => const Text('home stub')),
        ],
        redirect: (context, state) => null,
      ),
    ),
  );
}

void main() {
  late MockAuthRepository mockAuthRepository;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
  });

  testWidgets('shows a validation error and does not call the repository on empty submit', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.tap(find.byKey(const Key('location_submit_button')));
    await tester.pump();

    expect(find.text('Enter your location'), findsOneWidget);
    verifyNever(() => mockAuthRepository.updateLocation(any()));
  });

  testWidgets('successful submit navigates to /home', (tester) async {
    when(() => mockAuthRepository.updateLocation('San Francisco, CA')).thenAnswer((_) async {});

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('location_field')), 'San Francisco, CA');
    await tester.tap(find.byKey(const Key('location_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('home stub'), findsOneWidget);
  });

  testWidgets('tapping Skip for now navigates to /home without calling the repository', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.tap(find.byKey(const Key('location_skip_button')));
    await tester.pumpAndSettle();

    expect(find.text('home stub'), findsOneWidget);
    verifyNever(() => mockAuthRepository.updateLocation(any()));
  });
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `cd mobile && flutter test test/features/auth/location_screen_test.dart`
Expected: FAIL — `mobile/lib/features/auth/location_screen.dart` doesn't exist yet.

- [x] **Step 3: Implement the screen**

Create `mobile/lib/features/auth/location_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/features/auth/auth_repository.dart';

class LocationScreen extends ConsumerStatefulWidget {
  const LocationScreen({super.key});

  @override
  ConsumerState<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends ConsumerState<LocationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _locationController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    await ref.read(authRepositoryProvider).updateLocation(_locationController.text.trim());
    if (!mounted) return;
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 48),
                Text("Where are you located?", style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 24),
                TextFormField(
                  key: const Key('location_field'),
                  controller: _locationController,
                  decoration: const InputDecoration(labelText: 'Location', hintText: 'e.g. San Francisco, CA'),
                  validator: (value) => (value == null || value.trim().isEmpty) ? 'Enter your location' : null,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('location_submit_button'),
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Find Pros Near Me'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  key: const Key('location_skip_button'),
                  onPressed: () => context.go('/home'),
                  child: const Text('Skip for now'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

- [x] **Step 4: Run test to verify it passes**

Run: `cd mobile && flutter test test/features/auth/location_screen_test.dart`
Expected: PASS — 3 tests.

- [x] **Step 5: Commit**

```bash
git add mobile/lib/features/auth/location_screen.dart mobile/test/features/auth/location_screen_test.dart
git commit -m "feat(mobile): add Location screen"
```

---

### Task 10: Mobile — Forgot Password + Reset Password screens

**Files:**
- Create: `mobile/lib/features/auth/forgot_password_screen.dart`
- Create: `mobile/lib/features/auth/reset_password_screen.dart`
- Create: `mobile/test/features/auth/forgot_password_screen_test.dart`
- Create: `mobile/test/features/auth/reset_password_screen_test.dart`

**Interfaces:**
- Consumes: `authRepositoryProvider.requestPasswordReset()`/`confirmPasswordReset()` (Task 5).
- Produces: `class ForgotPasswordScreen`, `class ResetPasswordScreen`. Forgot Password success navigates to `context.go('/reset-password', extra: email)`. Reset Password success navigates to `context.go('/sign-in')`.

- [x] **Step 1: Write the failing test for Forgot Password**

Create `mobile/test/features/auth/forgot_password_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/forgot_password_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

Widget wrap(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/forgot-password',
        routes: [
          GoRoute(path: '/forgot-password', builder: (context, state) => const ForgotPasswordScreen()),
          GoRoute(
            path: '/reset-password',
            builder: (context, state) => Text('reset password stub: ${state.extra}'),
          ),
        ],
        redirect: (context, state) => null,
      ),
    ),
  );
}

void main() {
  late MockAuthRepository mockAuthRepository;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
  });

  testWidgets('shows a validation error on an invalid email', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('forgot_password_email_field')), 'not-an-email');
    await tester.tap(find.byKey(const Key('forgot_password_submit_button')));
    await tester.pump();

    expect(find.text('Enter a valid email'), findsOneWidget);
    verifyNever(() => mockAuthRepository.requestPasswordReset(any()));
  });

  testWidgets('successful request navigates to /reset-password with the email', (tester) async {
    when(() => mockAuthRepository.requestPasswordReset('jenna@example.com')).thenAnswer((_) async {});

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('forgot_password_email_field')), 'jenna@example.com');
    await tester.tap(find.byKey(const Key('forgot_password_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('reset password stub: jenna@example.com'), findsOneWidget);
  });
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `cd mobile && flutter test test/features/auth/forgot_password_screen_test.dart`
Expected: FAIL — `mobile/lib/features/auth/forgot_password_screen.dart` doesn't exist yet.

- [x] **Step 3: Implement Forgot Password**

Create `mobile/lib/features/auth/forgot_password_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/features/auth/auth_repository.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final email = _emailController.text.trim();
    await ref.read(authRepositoryProvider).requestPasswordReset(email);
    if (!mounted) return;
    context.go('/reset-password', extra: email);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 48),
                Text('Reset password', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text(
                  "Enter your email and we'll send you a code",
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                TextFormField(
                  key: const Key('forgot_password_email_field'),
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email address'),
                  validator: (value) => (value == null || !value.contains('@')) ? 'Enter a valid email' : null,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('forgot_password_submit_button'),
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Send code'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => context.go('/sign-in'),
                  child: const Text('Back to Sign In'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

- [x] **Step 4: Run test to verify it passes**

Run: `cd mobile && flutter test test/features/auth/forgot_password_screen_test.dart`
Expected: PASS — 2 tests.

- [x] **Step 5: Write the failing test for Reset Password**

Create `mobile/test/features/auth/reset_password_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/reset_password_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

Widget wrap(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/reset-password',
        routes: [
          GoRoute(path: '/reset-password', builder: (context, state) => const ResetPasswordScreen()),
          GoRoute(path: '/sign-in', builder: (context, state) => const Text('sign in stub')),
        ],
        redirect: (context, state) => null,
      ),
    ),
  );
}

void main() {
  late MockAuthRepository mockAuthRepository;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
  });

  testWidgets('shows a validation error when passwords do not match', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('reset_password_code_field')), '123456');
    await tester.enterText(find.byKey(const Key('reset_password_new_password_field')), 'newpassword123');
    await tester.enterText(find.byKey(const Key('reset_password_confirm_password_field')), 'different123');
    await tester.tap(find.byKey(const Key('reset_password_submit_button')));
    await tester.pump();

    expect(find.text('Passwords do not match'), findsOneWidget);
    verifyNever(() => mockAuthRepository.confirmPasswordReset(
          email: any(named: 'email'),
          code: any(named: 'code'),
          newPassword: any(named: 'newPassword'),
        ));
  });

  testWidgets('successful reset navigates to /sign-in', (tester) async {
    when(() => mockAuthRepository.confirmPasswordReset(
          email: 'jenna@example.com',
          code: '123456',
          newPassword: 'newpassword123',
        )).thenAnswer((_) async => true);

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('reset_password_code_field')), '123456');
    await tester.enterText(find.byKey(const Key('reset_password_new_password_field')), 'newpassword123');
    await tester.enterText(find.byKey(const Key('reset_password_confirm_password_field')), 'newpassword123');
    await tester.tap(find.byKey(const Key('reset_password_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('sign in stub'), findsOneWidget);
  });

  testWidgets('shows an error message on an invalid/expired code', (tester) async {
    when(() => mockAuthRepository.confirmPasswordReset(
          email: 'jenna@example.com',
          code: '000000',
          newPassword: 'newpassword123',
        )).thenAnswer((_) async => false);

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('reset_password_code_field')), '000000');
    await tester.enterText(find.byKey(const Key('reset_password_new_password_field')), 'newpassword123');
    await tester.enterText(find.byKey(const Key('reset_password_confirm_password_field')), 'newpassword123');
    await tester.tap(find.byKey(const Key('reset_password_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Invalid or expired code'), findsOneWidget);
  });
}
```

Note: this test's `wrap()` starts at `/reset-password` directly (bypassing the email `extra` normally passed from Forgot Password) — `ResetPasswordScreen` reads `GoRouterState.of(context).extra as String?` and must tolerate a `null` extra by falling back to an empty string for the test harness; the implementation below handles this.

- [x] **Step 6: Run test to verify it fails**

Run: `cd mobile && flutter test test/features/auth/reset_password_screen_test.dart`
Expected: FAIL — `mobile/lib/features/auth/reset_password_screen.dart` doesn't exist yet.

- [x] **Step 7: Implement Reset Password**

Create `mobile/lib/features/auth/reset_password_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/features/auth/auth_repository.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String get _email => (GoRouterState.of(context).extra as String?) ?? '';

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final isValid = await ref.read(authRepositoryProvider).confirmPasswordReset(
          email: _email,
          code: _codeController.text.trim(),
          newPassword: _newPasswordController.text,
        );

    if (!mounted) return;

    if (isValid) {
      context.go('/sign-in');
    } else {
      setState(() {
        _errorMessage = 'Invalid or expired code';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                Text('Enter your code', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 24),
                TextFormField(
                  key: const Key('reset_password_code_field'),
                  controller: _codeController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Reset Code'),
                  validator: (value) =>
                      (value == null || value.trim().length != 6) ? 'Enter the 6-digit code' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('reset_password_new_password_field'),
                  controller: _newPasswordController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'New Password'),
                  validator: (value) => (value == null || value.length < 8)
                      ? 'Password must be at least 8 characters'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('reset_password_confirm_password_field'),
                  controller: _confirmPasswordController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Confirm Password'),
                  validator: (value) =>
                      (value != _newPasswordController.text) ? 'Passwords do not match' : null,
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(_errorMessage!, style: const TextStyle(color: AppColors.error)),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('reset_password_submit_button'),
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Reset Password'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

- [x] **Step 8: Run test to verify it passes**

Run: `cd mobile && flutter test test/features/auth/reset_password_screen_test.dart`
Expected: PASS — 3 tests.

- [x] **Step 9: Commit**

```bash
git add mobile/lib/features/auth/forgot_password_screen.dart mobile/lib/features/auth/reset_password_screen.dart mobile/test/features/auth/forgot_password_screen_test.dart mobile/test/features/auth/reset_password_screen_test.dart
git commit -m "feat(mobile): add Forgot Password and Reset Password screens"
```

---

### Task 11: Mobile — wire routes into app_router, remove signed_out_placeholder

**Files:**
- Modify: `mobile/lib/core/router/app_router.dart`
- Modify: `mobile/test/core/router/app_router_test.dart`
- Delete: `mobile/lib/features/signed_out_placeholder/signed_out_placeholder_screen.dart`

**Interfaces:**
- Consumes: all six screens from Tasks 6-10.
- Produces: updated `appRouterProvider` — signed-out sessions land on `/sign-in` (not `/signed-out`); logged-in sessions are allowed on `/home`, `/verify-phone`, or `/location` (not forced to `/home` from those two).

- [x] **Step 1: Update the failing tests first**

Replace the entire contents of `mobile/test/core/router/app_router_test.dart` with:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/auth/auth_state.dart';
import 'package:mobile/features/splash/splash_screen.dart';

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._initial);
  final AuthState _initial;
  @override
  AuthState build() => _initial;
}

void main() {
  testWidgets('redirects to Sign In when there is no stored token', (tester) async {
    final container = ProviderContainer(
      overrides: [
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: null)),
        ),
        healthCheckProvider.overrideWith((ref) async => false),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: container.read(appRouterProvider)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('redirects to the home placeholder when a token is stored', (tester) async {
    final container = ProviderContainer(
      overrides: [
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: 'stored-token')),
        ),
        healthCheckProvider.overrideWith((ref) async => false),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: container.read(appRouterProvider)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home (placeholder)'), findsOneWidget);
  });

  testWidgets('a logged-in session is not bounced away from /verify-phone', (tester) async {
    final container = ProviderContainer(
      overrides: [
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: 'stored-token')),
        ),
        healthCheckProvider.overrideWith((ref) async => false),
      ],
    );
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    router.go('/verify-phone', extra: '+15555550123');
    await tester.pumpAndSettle();

    expect(find.text('Verify Phone'), findsOneWidget);
  });

  testWidgets('a logged-out session hitting /verify-phone directly is bounced to Sign In', (tester) async {
    final container = ProviderContainer(
      overrides: [
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: null)),
        ),
        healthCheckProvider.overrideWith((ref) async => false),
      ],
    );
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    router.go('/verify-phone', extra: '+15555550123');
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
  });
}
```

- [x] **Step 2: Run tests to verify they fail**

Run: `cd mobile && flutter test test/core/router/app_router_test.dart`
Expected: FAIL — no `/sign-in` or `/verify-phone` routes exist yet; the redirect still sends signed-out sessions to `/signed-out`.

- [x] **Step 3: Update the router**

Replace the entire contents of `mobile/lib/core/router/app_router.dart` with:

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/features/auth/auth_state.dart';
import 'package:mobile/features/auth/create_account_screen.dart';
import 'package:mobile/features/auth/forgot_password_screen.dart';
import 'package:mobile/features/auth/location_screen.dart';
import 'package:mobile/features/auth/reset_password_screen.dart';
import 'package:mobile/features/auth/sign_in_screen.dart';
import 'package:mobile/features/auth/verify_phone_screen.dart';
import 'package:mobile/features/home_placeholder/home_placeholder_screen.dart';
import 'package:mobile/features/splash/splash_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen(authNotifierProvider, (_, __) => notifyListeners());
    ref.listen(healthCheckProvider, (_, __) => notifyListeners());
  }
}

const _authOnlyRoutes = {'/sign-in', '/create-account', '/forgot-password', '/reset-password'};
const _postSignupRoutes = {'/verify-phone', '/location'};

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/home', builder: (context, state) => const HomePlaceholderScreen()),
      GoRoute(path: '/sign-in', builder: (context, state) => const SignInScreen()),
      GoRoute(path: '/create-account', builder: (context, state) => const CreateAccountScreen()),
      GoRoute(path: '/verify-phone', builder: (context, state) => const VerifyPhoneScreen()),
      GoRoute(path: '/location', builder: (context, state) => const LocationScreen()),
      GoRoute(path: '/forgot-password', builder: (context, state) => const ForgotPasswordScreen()),
      GoRoute(path: '/reset-password', builder: (context, state) => const ResetPasswordScreen()),
    ],
    redirect: (context, state) {
      final authState = ref.read(authNotifierProvider);
      final healthCheck = ref.read(healthCheckProvider);
      final location = state.matchedLocation;

      if (authState.isChecking || healthCheck.isLoading) {
        return location == '/splash' ? null : '/splash';
      }
      if (authState.isLoggedIn) {
        if (location == '/home' || _postSignupRoutes.contains(location)) return null;
        return '/home';
      }
      return _authOnlyRoutes.contains(location) ? null : '/sign-in';
    },
  );
});
```

- [x] **Step 4: Delete the now-unused placeholder**

```bash
rm -rf mobile/lib/features/signed_out_placeholder
```

- [x] **Step 5: Run tests to verify they pass**

Run: `cd mobile && flutter test test/core/router/app_router_test.dart`
Expected: PASS — 4 tests.

- [x] **Step 6: Run the full mobile suite**

Run: `cd mobile && flutter test`
Expected: PASS — all tests across every file (Foundation's + this plan's) green, no references to the deleted `signed_out_placeholder` remain anywhere (check `mobile/test/widget_test.dart` doesn't reference `SignedOutPlaceholderScreen` — it currently only asserts `SplashScreen` is found, per Foundation's Task 7, so it should be unaffected).

- [x] **Step 7: Run static analysis**

Run: `cd mobile && flutter analyze`
Expected: no issues — confirms the deleted placeholder has no other references.

- [x] **Step 8: Commit**

```bash
git add mobile/lib/core/router/app_router.dart mobile/test/core/router/app_router_test.dart
git rm -r mobile/lib/features/signed_out_placeholder
git commit -m "feat(mobile): wire auth flow into the router, replace signed_out_placeholder"
```

---

### Task 12: Manual end-to-end verification

This step is not automated — it's the spec's definition of done and needs a running emulator/simulator plus the backend.

- [ ] **Step 1: Start the backend**

`cd backend && npm run dev` (needs a configured `backend/.env`).

- [ ] **Step 2: Start an Android emulator or iOS simulator**

- [ ] **Step 3: Run the app pointed at the local backend**

Android emulator: `cd mobile && flutter run --dart-define=API_BASE_URL=http://10.0.2.2:<port>/api` (use the actual port from `backend/.env`'s `PORT`, e.g. `4000`).

- [ ] **Step 4: Walk the full flow**

1. App boots to Sign In (no stored session yet).
2. Tap "Create account" → fill in full name, a fresh email, a fresh E.164 phone (e.g. `+15555550199`), and a password of 8+ characters → Continue.
3. Expected: lands on Verify Phone. Check the backend terminal for the console-logged OTP code (`[dev] SMS to ...: Your ServLocal verification code is ######`, from the existing `otp.service.ts`/`twilio.service.ts` fallback).
4. Enter that code → Verify. Expected: lands on Location.
5. Enter a location → Find Pros Near Me. Expected: lands on the Home placeholder.
6. Manually clear the stored token (there is no Sign Out UI yet — per the spec's explicitly-out-of-scope note, e.g. temporarily call `flutter_secure_storage`'s clear via a debug action, or uninstall/reinstall the app on the emulator) and relaunch.
7. Expected: lands back on Sign In. Sign in with the email/password from step 2. Expected: lands on Home.
8. From Sign In, tap "Forgot password?" → enter the same email → Send code. Expected: lands on Enter your code. Check the backend terminal for the console-logged reset code (`[dev] Password reset code for ...`).
9. Enter that code + a new password (8+ characters) twice → Reset Password. Expected: lands back on Sign In.
10. Sign in with the *new* password. Expected: lands on Home, confirming the reset actually took effect.

- [ ] **Step 5: Report results**

Confirm each numbered expectation above was met, or note which step diverged and what was observed instead.

## Definition of Done

- [ ] All 12 tasks committed. (11 of 12 — Task 12 is manual, pending)
- [x] `cd backend && npm test` passes (existing suite + new signup/password-reset tests). — 227/227 passing, 16/16 suites.
- [x] `cd mobile && flutter test` passes (existing suite + all new screen/repository/router tests). — 47/47 passing.
- [x] `cd mobile && flutter analyze` reports no issues.
- [ ] Manual verification (Task 12) confirms the full signup → verify → location → home → sign-in → forgot-password → reset → sign-in-with-new-password flow works against the real local backend.
