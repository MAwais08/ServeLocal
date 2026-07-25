# Mobile Auth Subsystem Integration Design Spec

**Date:** 2026-07-25  
**Subsystem:** Mobile Frontend (`mobile/`) & Backend API (`backend/`)  
**Status:** Approved by User  

---

## 1. Overview

This design spec outlines the full integration of the Flutter mobile app's Authentication flow (`mobile/lib/screens/auth/`) with the live Express/TypeScript backend API (`backend/src/controllers/auth.controller.ts` & `/api/users/me`).

It eliminates silent offline dummy fallbacks in favor of strict live API communication, secure JWT token storage, session hydration on app startup, and real-time backend error handling across all auth screens.

---

## 2. Key Architecture & Components

```
+-----------------------------------------------------------------------+
|                              Flutter UI                               |
|   (SignInScreen, CreateAccountScreen, VerifyPhoneScreen, SplashScreen) |
+-----------------------------------------------------------------------+
                                   |
                                   v
+-----------------------------------------------------------------------+
|                    SessionState / SignupController                    |
|                (Manages user state, busy state, errors)               |
+-----------------------------------------------------------------------+
                                   |
                                   v
+-----------------------------------------------------------------------+
|                          AuthService Layer                            |
|             (mobile/lib/services/auth_service.dart)                   |
+-----------------------------------------------------------------------+
                                   |
                   +---------------+---------------+
                   |                               |
                   v                               v
+------------------------------------+   +------------------------------+
|             ApiClient              |   |         TokenStorage         |
|  (HTTP client, BaseURL, Bearer JWT)|   |  (Persists JWT in SharedPreferences)|
+------------------------------------+   +------------------------------+
                   |
                   v
+-----------------------------------------------------------------------+
|                             Node Backend                              |
|          POST /api/auth/login, POST /api/auth/signup, etc.            |
+-----------------------------------------------------------------------+
```

---

## 3. Detailed Component Specifications

### 3.1 Token Storage (`mobile/lib/services/token_storage.dart`)
- **Responsibility:** Persist and retrieve the JWT authentication token across app launches.
- **Implementation:** Uses `shared_preferences` key `jwt_token`.
- **Methods:**
  - `Future<void> saveToken(String token)`
  - `Future<String?> getToken()`
  - `Future<void> clearToken()`

### 3.2 ApiClient Updates (`mobile/lib/services/api_client.dart`)
- **Headers:** Automatically includes `Authorization: Bearer <token>` when token is present.
- **Error Parsing:** Standardizes `ApiException` messages extracted from backend JSON responses (`{ "error": "Message" }` or nested Zod field errors).
- **Phone Helper:** Provides helper for formatting US phone numbers to E.164 (`+1XXXXXXXXXX`).

### 3.3 AuthService Layer (`mobile/lib/services/auth_service.dart`)
Replaces dummy fallbacks with real API endpoints:
1. `signIn({ required String email, required String password })`:
   - `POST /api/auth/login` -> `{ token, user }`
   - Stores token via `TokenStorage` and sets `ApiClient.token`.
2. `register(SignupDraft draft, UserRole role)`:
   - Formats `phone` to E.164 format.
   - `POST /api/auth/signup` with `{ email, password, fullName: draft.name, phone }`.
   - Stores token via `TokenStorage` and sets `ApiClient.token`.
3. `sendOtp(String phone)`:
   - `POST /api/auth/send-otp` with `{ phone }`.
4. `verifyOtp(String phone, String code)`:
   - `POST /api/auth/verify-otp` with `{ phone, code }`.
5. `requestPasswordReset(String email)`:
   - `POST /api/auth/password-reset/request` with `{ email }`.
6. `confirmPasswordReset(String email, String code, String newPassword)`:
   - `POST /api/auth/password-reset/confirm` with `{ email, code, newPassword }`.
7. `fetchCurrentUser()`:
   - `GET /api/users/me` -> returns authenticated `AppUser`.
8. `updateLocation(String location)`:
   - `PATCH /api/users/me` with `{ location }`.

### 3.4 Session Lifecycle & State (`SessionState`)
- **`tryRestoreSession()`**: Called by `SplashScreen`. Reads token from `TokenStorage`. If token exists, calls `AuthService.fetchCurrentUser()`.
  - If valid -> sets `_user` & `_role`, redirects to Home.
  - If 401/expired -> clears `TokenStorage` & token, redirects to Sign In.
- **`signOut()`**: Clears `TokenStorage`, resets `ApiClient.token = null`, sets `_user = null`.

### 3.5 Screen Error Handling
- **`SignInScreen`**: Displays inline error banner when `ApiException` is caught (e.g. 401 "Invalid email or password", 403 "This account has been suspended").
- **`CreateAccountScreen`**: Displays 409 conflict errors ("An account with this email/phone already exists").
- **`VerifyPhoneScreen`**: Displays 400 error ("Invalid or expired code").
- **`ForgotPasswordScreen`**: Displays status/error messages for reset code requests and password updates.

---

## 4. Verification & Testing Strategy

1. **Unit & Integration Tests (`mobile/test/`)**:
   - Test `TokenStorage` save/read/clear logic with mocked SharedPreferences.
   - Test `AuthService` API response mapping and `ApiException` throwing.
   - Test `SessionState.tryRestoreSession()` hydration and sign out logic.

2. **Static Analysis (`flutter analyze`)**:
   - Maintain baseline of exactly **2 issues** (pre-existing `withOpacity` in `client_account_screens.dart`). No new warnings or errors.

3. **Backend Test Suite (`npm test` in `backend/`)**:
   - Ensure all 227 backend tests continue passing cleanly.
