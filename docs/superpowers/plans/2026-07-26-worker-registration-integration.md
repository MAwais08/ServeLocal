# Worker Registration & Mock Subscription Integration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Integrate the multi-step Worker Registration flow in Flutter (`mobile/`) with the Node.js Express PostgreSQL backend (`backend/`), completing profile creation, trade category mapping, location persistence, and mock Stripe 30-day trial subscription activation.

**Architecture:** Backend exposes `POST /api/subscriptions/mock-trial` to set worker `subscriptionStatus` to `'TRIALING'`. Mobile `WorkerRegistrationScreen` (Step 3) resolves trade to category ID, calls `POST /api/workers/profile`, uploads avatar and location. `WorkerPlanScreen` (Step 4) validates card inputs and calls `POST /api/subscriptions/mock-trial` before transitioning to `WorkerLiveScreen`.

**Tech Stack:** Node.js, Express, TypeScript, Prisma ORM, PostgreSQL, Flutter, Dart, Provider.

## Global Constraints
- Light mode design system (`SL` tokens in `mobile/lib/theme.dart`).
- E.164 phone number formatting (`+92XXXXXXXXXX`).
- Flat $5/month model with 1-month free trial; cash-first client payments.
- All Flutter tests (`flutter test`) must pass (26 tests).
- `flutter analyze` must pass with 0 issues.

---

### Task 1: Backend `POST /api/subscriptions/mock-trial` Endpoint

**Files:**
- Modify: `backend/src/controllers/subscriptions.controller.ts:180-193`
- Modify: `backend/src/routes/subscriptions.routes.ts:10-17`
- Test: `backend/tests/subscriptions.test.ts`

**Interfaces:**
- Consumes: Authenticated `userId` from `req.user`.
- Produces: `POST /api/subscriptions/mock-trial` returning `{ subscriptionStatus: 'TRIALING', currentPeriodEnd: string }`.

- [ ] **Step 1: Write the failing test**

```typescript
describe('POST /api/subscriptions/mock-trial', () => {
  it('activates 30-day free trial for worker profile', async () => {
    const res = await request(app)
      .post('/api/subscriptions/mock-trial')
      .set('Authorization', `Bearer ${workerToken}`);

    expect(res.status).toBe(200);
    expect(res.body.subscriptionStatus).toBe('TRIALING');
    expect(res.body.currentPeriodEnd).toBeDefined();
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/subscriptions.test.ts -t "mock-trial"`
Expected: FAIL (404 or endpoint missing)

- [ ] **Step 3: Implement `startMockTrial` controller and route**

```typescript
export async function startMockTrial(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  let profile = await prisma.workerProfile.findUnique({ where: { userId } });
  if (!profile) {
    // Auto-create minimal profile if missing
    const defaultCategory = await prisma.category.findFirst();
    if (!defaultCategory) {
      res.status(400).json({ error: 'No category found in database' });
      return;
    }
    profile = await prisma.workerProfile.create({
      data: {
        userId,
        categoryId: defaultCategory.id,
        trade: defaultCategory.name,
        visitFee: 50,
      },
    });
  }

  const periodEnd = new Date();
  periodEnd.setDate(periodEnd.getDate() + 30);

  const updated = await prisma.workerProfile.update({
    where: { userId },
    data: {
      subscriptionStatus: 'TRIALING',
      currentPeriodEnd: periodEnd,
    },
  });

  res.status(200).json({
    subscriptionStatus: updated.subscriptionStatus,
    currentPeriodEnd: updated.currentPeriodEnd,
  });
}
```

Register in `backend/src/routes/subscriptions.routes.ts`:
```typescript
subscriptionsRouter.post('/mock-trial', requireAuth, asyncHandler(startMockTrial));
```

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/subscriptions.test.ts -t "mock-trial"`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/subscriptions.controller.ts backend/src/routes/subscriptions.routes.ts backend/tests/subscriptions.test.ts
git commit -m "feat: add POST /api/subscriptions/mock-trial endpoint"
```

---

### Task 2: Backend `createWorkerProfile` Flexibility & Category Lookup

**Files:**
- Modify: `backend/src/controllers/workers.controller.ts:30-80`
- Test: `backend/tests/workers.test.ts`

**Interfaces:**
- Consumes: `{ categoryId?: string, trade: string, visitFee?: number }`
- Produces: `POST /api/workers/profile` creating or updating existing WorkerProfile for user.

- [ ] **Step 1: Write the failing test**

```typescript
it('upserts worker profile if categoryId is omitted by resolving trade name', async () => {
  const res = await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${workerToken}`)
    .send({ trade: 'Plumbing', visitFee: 50 });

  expect(res.status).toBe(201);
  expect(res.body.trade).toBe('Plumbing');
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/workers.test.ts -t "upserts worker profile"`
Expected: FAIL (400 validation error on categoryId)

- [ ] **Step 3: Update `createWorkerProfileSchema` and controller logic**

```typescript
const createWorkerProfileSchema = z.object({
  categoryId: z.string().uuid().optional(),
  trade: z.string().min(2),
  bio: z.string().optional(),
  serviceArea: z.string().optional(),
  visitFee: z.number().positive().optional().default(50),
});
```

In `createWorkerProfile`:
If `categoryId` is missing, query `prisma.category.findFirst({ where: { name: { contains: trade, mode: 'insensitive' } } })`. Fall back to first category if not matched.
If profile already exists for `userId`, perform `prisma.workerProfile.update` instead of rejecting with 409.

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/workers.test.ts`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/workers.controller.ts backend/tests/workers.test.ts
git commit -m "feat: allow flexible worker profile creation and upserting"
```

---

### Task 3: Mobile `AuthService` Helper Methods for Worker Profile & Mock Trial

**Files:**
- Modify: `mobile/lib/services/auth_service.dart:120-146`
- Test: `mobile/test/services/auth_service_test.dart`

**Interfaces:**
- Consumes: `AuthService.createWorkerProfile(...)`, `AuthService.startMockTrial()`.
- Produces: API methods invoking `/workers/profile` and `/subscriptions/mock-trial`.

- [ ] **Step 1: Write the failing unit test**

```dart
test('AuthService.startMockTrial calls POST /subscriptions/mock-trial', () async {
  final service = AuthService(api: mockApi);
  final res = await service.startMockTrial();
  expect(res['subscriptionStatus'], 'TRIALING');
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/services/auth_service_test.dart`
Expected: FAIL (`startMockTrial` method missing)

- [ ] **Step 3: Implement methods in `AuthService`**

```dart
Future<Map<String, dynamic>> createWorkerProfile({
  required String trade,
  String? categoryId,
  String? serviceArea,
  double visitFee = 50.0,
}) async {
  final res = await _api.post('/workers/profile', {
    'trade': trade,
    if (categoryId != null) 'categoryId': categoryId,
    if (serviceArea != null) 'serviceArea': serviceArea,
    'visitFee': visitFee,
  });
  return res as Map<String, dynamic>;
}

Future<Map<String, dynamic>> startMockTrial() async {
  final res = await _api.post('/subscriptions/mock-trial', {});
  return res as Map<String, dynamic>;
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/services/auth_service_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/services/auth_service.dart mobile/test/services/auth_service_test.dart
git commit -m "feat: add createWorkerProfile and startMockTrial to AuthService"
```

---

### Task 4: Mobile `WorkerRegistrationScreen` Step 3 Backend Integration

**Files:**
- Modify: `mobile/lib/screens/worker/worker_registration_screen.dart:70-130`
- Test: `mobile/test/widget_test.dart`

**Interfaces:**
- Consumes: User inputs (Avatar, Trade, `SLLocationCard`, Radius, Docs).
- Produces: Saved worker profile in PostgreSQL and route push to `Routes.workerPlan`.

- [ ] **Step 1: Write the failing widget test**

Verify `WorkerRegistrationScreen` Step 3 calls `createWorkerProfile` and updates session user profile.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widget_test.dart`

- [ ] **Step 3: Wire `_continueStep3` in `WorkerRegistrationScreen`**

```dart
Future<void> _continueStep3() async {
  final signup = context.read<SignupController>();
  final session = context.read<SessionState>();
  
  setState(() => _errorMessage = null);
  
  try {
    if (signup.draft.avatarBytes != null) {
      await AuthService().uploadAvatar(signup.draft.avatarBytes!);
    }
    if (signup.draft.location.trim().isNotEmpty) {
      await session.updateLocation(signup.draft.location.trim());
    }
    
    await AuthService().createWorkerProfile(
      trade: _selectedTrade,
      serviceArea: '${signup.draft.location} · $_selectedRadius',
    );
    
    session.adopt(signup.draft.toUser(UserRole.pro));
    if (!mounted) return;
    Navigator.pushNamed(context, Routes.workerPlan);
  } catch (e) {
    if (!mounted) return;
    slSnack(context, 'Failed to save profile: ${e.toString()}', icon: Icons.error_outline);
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter analyze` and `flutter test`
Expected: 0 issues, 26 passed

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/screens/worker/worker_registration_screen.dart
git commit -m "feat: integrate Step 3 worker profile creation with backend"
```

---

### Task 5: Mobile `WorkerPlanScreen` Step 4 Card Validation & Trial Activation

**Files:**
- Modify: `mobile/lib/screens/worker/worker_plan_screen.dart:36-45`
- Test: `mobile/test/widget_test.dart`

**Interfaces:**
- Consumes: Card details form submission.
- Produces: Backend trial activation & transition to `WorkerLiveScreen`.

- [ ] **Step 1: Write/Update widget test for `WorkerPlanScreen`**

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widget_test.dart`

- [ ] **Step 3: Update `_start` in `WorkerPlanScreen`**

```dart
Future<void> _start() async {
  if (!_formKey.currentState!.validate()) return;
  FocusScope.of(context).unfocus();
  setState(() => _busy = true);
  try {
    await AuthService().startMockTrial();
    final session = context.read<SessionState>();
    final user = session.user;
    if (user != null) {
      session.adopt(AppUser(
        id: user.id,
        name: user.name,
        email: user.email,
        phone: user.phone,
        role: UserRole.pro,
        location: user.location,
        avatarUrl: user.avatarUrl,
      ));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    Navigator.pushNamed(context, Routes.workerLive);
  } catch (e) {
    if (!mounted) return;
    setState(() => _busy = false);
    slSnack(context, 'Payment verification failed. Please check card details.', icon: Icons.error_outline);
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter analyze` and `flutter test`
Expected: 0 issues, 26 passed

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/screens/worker/worker_plan_screen.dart
git commit -m "feat: integrate WorkerPlanScreen with mock trial activation"
```
