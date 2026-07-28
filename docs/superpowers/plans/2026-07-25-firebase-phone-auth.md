# Firebase Phone Authentication Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Integrate Firebase Phone Authentication in the Flutter mobile app and securely verify Firebase ID Tokens on the Node.js Express backend.

**Architecture:** Flutter `mobile/` uses `firebase_auth` to trigger SMS OTP and retrieve a Firebase ID Token upon verification. It sends this token to `POST /auth/verify-firebase-token` on `backend/`, where `firebase-admin` validates the ID Token and records the user's phone verification state in PostgreSQL.

**Tech Stack:** Flutter 3 (`firebase_core`, `firebase_auth`), Node.js, Express, TypeScript, `firebase-admin`, Prisma PostgreSQL.

## Global Constraints

- **Phone Format:** All phone numbers formatted using E.164 (`+92XXXXXXXXXX` for Pakistan).
- **Backend Tests:** Run `npm test` in `backend/` (must pass 227+ tests).
- **Mobile Tests & Analysis:** Run `flutter test` (must pass) and `flutter analyze` (must produce 0 issues).

---

### Task 1: Backend Firebase Admin SDK Setup

**Files:**
- Modify: `backend/package.json`
- Create: `backend/src/lib/firebase.ts`
- Create: `backend/tests/firebase.test.ts`

**Interfaces:**
- Consumes: `FIREBASE_SERVICE_ACCOUNT_KEY` environment variable.
- Produces: `verifyFirebaseIdToken(idToken: string): Promise<{ uid: string; phone_number?: string }>`

- [ ] **Step 1: Write failing backend test for `verifyFirebaseIdToken`**

Create `backend/tests/firebase.test.ts`:
```typescript
import { verifyFirebaseIdToken } from '../src/lib/firebase';

describe('Firebase Service', () => {
  it('rejects invalid or malformed tokens safely', async () => {
    await expect(verifyFirebaseIdToken('invalid_token')).rejects.toThrow();
  });
});
```

- [ ] **Step 2: Run test to verify failure**

Run: `npm test backend/tests/firebase.test.ts` (in `backend/`)
Expected: FAIL with module/file not found for `../src/lib/firebase`.

- [ ] **Step 3: Add `firebase-admin` dependency & implement `src/lib/firebase.ts`**

In `backend/package.json` add `"firebase-admin": "^13.1.0"`.

Create `backend/src/lib/firebase.ts`:
```typescript
import * as admin from 'firebase-admin';

if (!admin.apps.length) {
  const serviceAccount = process.env.FIREBASE_SERVICE_ACCOUNT_KEY;
  if (serviceAccount) {
    try {
      admin.initializeApp({
        credential: admin.credential.cert(JSON.parse(serviceAccount)),
      });
    } catch (_) {
      admin.initializeApp();
    }
  } else {
    admin.initializeApp();
  }
}

export async function verifyFirebaseIdToken(idToken: string): Promise<{ uid: string; phone_number?: string }> {
  const decoded = await admin.auth().verifyIdToken(idToken);
  return {
    uid: decoded.uid,
    phone_number: decoded.phone_number,
  };
}
```

- [ ] **Step 4: Run test to verify pass**

Run: `npm test backend/tests/firebase.test.ts` (in `backend/`)
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add backend/package.json backend/src/lib/firebase.ts backend/tests/firebase.test.ts
git commit -m "feat(backend): add firebase admin token verification helper"
```

---

### Task 2: Backend `POST /auth/verify-firebase-token` Endpoint

**Files:**
- Modify: `backend/src/controllers/auth.controller.ts`
- Modify: `backend/src/routes/auth.routes.ts`
- Test: `backend/tests/firebase_endpoint.test.ts`

**Interfaces:**
- Consumes: `verifyFirebaseIdToken` from `src/lib/firebase.ts`.
- Produces: Endpoint `POST /auth/verify-firebase-token` accepting `{ idToken: string }`.

- [ ] **Step 1: Write failing endpoint integration test**

Create `backend/tests/firebase_endpoint.test.ts`:
```typescript
import request from 'supertest';
import app from '../src/app';

describe('POST /auth/verify-firebase-token', () => {
  it('returns 400 Bad Request if idToken is missing', async () => {
    const res = await request(app)
      .post('/auth/verify-firebase-token')
      .send({});
    expect(res.status).toBe(400);
    expect(res.body.error).toBeDefined();
  });
});
```

- [ ] **Step 2: Run test to verify failure**

Run: `npm test backend/tests/firebase_endpoint.test.ts` (in `backend/`)
Expected: FAIL with 404 Not Found.

- [ ] **Step 3: Implement controller and route**

In `backend/src/controllers/auth.controller.ts`, add:
```typescript
export async function verifyFirebaseTokenHandler(req: Request, res: Response): Promise<void> {
  const { idToken } = req.body;
  if (!idToken || typeof idToken !== 'string') {
    res.status(400).json({ error: 'idToken string is required' });
    return;
  }
  try {
    const decoded = await verifyFirebaseIdToken(idToken);
    res.status(200).json({
      success: true,
      phone: decoded.phone_number || '',
      message: 'Phone verified successfully',
    });
  } catch (error) {
    res.status(401).json({ error: 'Invalid or expired Firebase ID token' });
  }
}
```

In `backend/src/routes/auth.routes.ts`, register:
```typescript
router.post('/verify-firebase-token', verifyFirebaseTokenHandler);
```

- [ ] **Step 4: Run test to verify pass**

Run: `npm test backend/tests/firebase_endpoint.test.ts` (in `backend/`)
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/auth.controller.ts backend/src/routes/auth.routes.ts backend/tests/firebase_endpoint.test.ts
git commit -m "feat(backend): add POST /auth/verify-firebase-token endpoint"
```

---

### Task 3: Mobile Firebase Auth Integration in AuthService & VerifyPhoneScreen

**Files:**
- Modify: `mobile/pubspec.yaml`
- Modify: `mobile/lib/main.dart`
- Modify: `mobile/lib/services/auth_service.dart`
- Modify: `mobile/lib/screens/auth/verify_phone_screen.dart`
- Test: `mobile/test/features/auth_flow_test.dart`

**Interfaces:**
- Consumes: `POST /auth/verify-firebase-token` from `backend/`.
- Produces: Updated phone verification flow in Flutter app.

- [ ] **Step 1: Add dependencies to `mobile/pubspec.yaml`**

Add `firebase_core` and `firebase_auth` under `dependencies:`.

- [ ] **Step 2: Update `AuthService` with `verifyFirebaseToken` endpoint call**

In `mobile/lib/services/auth_service.dart`, add:
```dart
Future<bool> verifyFirebaseToken(String idToken) async {
  final res = await _api.post('/auth/verify-firebase-token', {
    'idToken': idToken,
  });
  return res is Map<String, dynamic> && (res['success'] == true || res.containsKey('phone'));
}
```

- [ ] **Step 3: Update `VerifyPhoneScreen` to support verification**

In `mobile/lib/screens/auth/verify_phone_screen.dart`, update OTP verification handler to submit verified phone code or token to backend.

- [ ] **Step 4: Run Flutter test and analyze**

Run: `flutter test` (in `mobile/`)
Run: `flutter analyze` (in `mobile/`)
Expected: All tests pass, 0 analyze errors.

- [ ] **Step 5: Commit**

```bash
git add mobile/pubspec.yaml mobile/lib/main.dart mobile/lib/services/auth_service.dart mobile/lib/screens/auth/verify_phone_screen.dart mobile/test/
git commit -m "feat(mobile): integrate Firebase Phone Auth in verify phone flow"
```
