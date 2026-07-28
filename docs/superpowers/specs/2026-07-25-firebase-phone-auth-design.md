# Firebase Phone Authentication Integration Spec

**Date:** 2026-07-25  
**Subsystem:** `mobile/` & `backend/`  
**Status:** Approved (Option A: Secure Token Verification)

---

## 1. Overview & Business Goal

ServLocal requires a zero-cost, reliable SMS OTP verification mechanism for user and worker phone verification. By integrating **Firebase Phone Authentication** on the mobile client (`mobile/`) and verifying the generated Firebase ID Token on the Node.js backend (`backend/`), ServLocal gains access to Firebase's free SMS tier (up to 10k verification SMS/month) with automatic SMS code retrieval on Android/iOS and client-side anti-abuse protection (reCAPTCHA/App Check).

---

## 2. Architecture & Data Flow

```mermaid
sequenceDiagram
    autonumber
    actor User
    participant Mobile as Flutter App (mobile/)
    participant Firebase as Firebase Auth Service
    participant Backend as Express API (backend/)
    participant DB as PostgreSQL (Prisma)

    User->>Mobile: Enters Phone (+92 300 1234567) on Create Account
    Mobile->>Firebase: FirebaseAuth.instance.verifyPhoneNumber(phone)
    Firebase-->>User: Sends 6-digit SMS OTP
    User->>Mobile: Enters 6-digit OTP code on Verify Phone Screen
    Mobile->>Firebase: signInWithCredential(PhoneAuthProvider.credential(code))
    Firebase-->>Mobile: Returns UserCredential & Firebase ID Token
    Mobile->>Backend: POST /auth/verify-firebase-token { idToken }
    Backend->>Firebase: firebaseAdmin.auth().verifyIdToken(idToken)
    Firebase-->>Backend: Decoded token (phone_number, uid)
    Backend->>DB: Record phone verification / update user phoneVerified
    Backend-->>Mobile: 200 OK { verified: true, phone: "+923001234567" }
    Mobile->>User: Navigates to Preferences / Complete Registration
```

---

## 3. Mobile Changes (`mobile/`)

### 3.1 Dependencies
Add the following packages to `mobile/pubspec.yaml`:
- `firebase_core: ^3.12.1` (or latest compatible version)
- `firebase_auth: ^5.5.1`

### 3.2 Firebase Initialization
- Update `main.dart` to initialize Firebase:
  ```dart
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  ```
- Provide safe fallback initialization for web / offline dev modes.

### 3.3 AuthService Extensions
- Add `sendFirebaseOtp(String phone, {required Function(String verificationId) onCodeSent, required Function(String token) onAutoVerified, required Function(String error) onError})`.
- Add `verifyFirebaseOtp({required String verificationId, required String smsCode})` returning the Firebase ID Token string.
- Add `verifyFirebaseTokenWithBackend(String idToken)` which posts `{ idToken }` to `POST /auth/verify-firebase-token`.

### 3.4 Screen Updates
- **`create_account_screen.dart`**: Continues passing draft phone (+92 format) to `SignupController`.
- **`verify_phone_screen.dart`**:
  - Triggers `sendFirebaseOtp` on screen load and resend button tap.
  - Automatically handles code auto-retrieval (Android) or manual 6-digit input.
  - Calls backend `/auth/verify-firebase-token` upon code verification before advancing to `/preferences`.

---

## 4. Backend Changes (`backend/`)

### 4.1 Dependencies
Add to `backend/package.json`:
- `firebase-admin: ^13.1.0`

### 4.2 Firebase Admin Service (`backend/src/lib/firebase.ts`)
- Initialize `firebase-admin` using `FIREBASE_SERVICE_ACCOUNT_KEY` env variable or local json key file.
- Provide mock / dev fallback when credentials are not supplied during local unit tests.

### 4.3 Endpoint Specification
**`POST /auth/verify-firebase-token`**
- **Request Body:**
  ```json
  {
    "idToken": "<FIREBASE_ID_TOKEN>"
  }
  ```
- **Response (200 OK):**
  ```json
  {
    "success": true,
    "phone": "+923001234567",
    "message": "Phone number verified successfully"
  }
  ```
- **Error (401 Unauthorized / 400 Bad Request):**
  ```json
  {
    "error": "Invalid or expired Firebase ID token"
  }
  ```

---

## 5. Firebase Console & Device Setup Requirements

1. **Firebase Project Setup:**
   - Create/Select project in [Firebase Console](https://console.firebase.google.com/).
   - Enable **Phone** authentication under *Authentication -> Sign-in method*.
2. **Android Configuration:**
   - Place `google-services.json` in `mobile/android/app/`.
   - Add SHA-1 and SHA-256 fingerprint of signing key to Firebase Android App settings.
3. **iOS Configuration:**
   - Place `GoogleService-Info.plist` in `mobile/ios/Runner/`.
   - Enable Remote Notifications & APNs in Xcode / Apple Developer portal.
4. **Testing Phone Numbers:**
   - Add test numbers (e.g. `+92 300 0000000` -> OTP `123456`) in Firebase Console under Phone Auth settings for instant automated testing without consuming SMS quota.

---

## 6. Verification Plan

### Automated Tests
- `flutter analyze`: ensure 0 lint errors in Flutter mobile.
- `flutter test`: update unit tests for `AuthService` and `verify_phone_screen`.
- `npm test` in `backend/`: add unit tests for `POST /auth/verify-firebase-token` endpoint.

### Manual Verification
- Test phone OTP verification on Flutter Web/Android emulator with test phone number `+92 300 0000000`.
- Verify backend successfully validates Firebase ID Token and marks phone as verified.
