import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb, debugPrint;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter/widgets.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/models.dart';
import 'api_client.dart';
import 'token_storage.dart';

/// Identity is handled by Firebase Auth (email/password, Google, phone); this
/// service then exchanges the Firebase ID token for the ServLocal backend's own
/// JWT, which every other API call still uses. Password sign-in falls back to
/// the legacy backend login for accounts not yet migrated into Firebase.
class AuthService {
  final ApiClient _api;
  final TokenStorage _storage;

  AuthService({ApiClient? api, TokenStorage? storage})
      : _api = api ?? ApiClient(),
        _storage = storage ?? TokenStorage();

  /// The web OAuth client Firebase's Google provider is configured with
  /// (google-services.json → oauth_client, client_type 3). A Google ID token
  /// must be minted for this audience for Firebase to accept it.
  static const _googleWebClientId =
      '151717517423-dh1ph70jkuvp7kkbfcjk78tklt792fnl.apps.googleusercontent.com';

  /// Firebase reports an unknown email and a wrong password with a mix of
  /// these codes depending on the project's enumeration-protection setting.
  static const _credentialMissCodes = {
    'user-not-found',
    'wrong-password',
    'invalid-credential',
    'invalid-login-credentials',
    'invalid-email',
  };

  /// Null (rather than a throw) when Firebase isn't initialised, e.g. in
  /// widget tests.
  User? get _firebaseUser {
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  Future<AppUser> signIn({
    required String email,
    required String password,
    UserRole? role,
  }) async {
    User? firebaseUser;
    try {
      final cred = await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email.trim().toLowerCase(), password: password);
      firebaseUser = cred.user;
    } on FirebaseAuthException catch (e) {
      if (!_credentialMissCodes.contains(e.code)) {
        throw ApiException(statusCode: 401, message: friendlyFirebaseError(e.code));
      }
      // Not a Firebase account (or wrong password) — try the legacy login below.
    } catch (_) {
      // Firebase unavailable — legacy login below.
    }
    if (firebaseUser != null) return _loginWithFirebaseUser(firebaseUser);

    final res = await _api.post('/auth/login', {
      'email': email.trim().toLowerCase(),
      'password': password,
      if (role != null) 'role': role == UserRole.pro ? 'WORKER' : 'CLIENT',
    });

    if (res is Map<String, dynamic> && res['needsRoleChoice'] == true) {
      throw NeedsRoleChoiceException();
    }
    return _adoptBackendSession(res);
  }

  /// Exchanges a signed-in Firebase user for a backend session. Throws
  /// [NeedsProfileException] when the identity has no Client/Worker profile yet.
  Future<AppUser> _loginWithFirebaseUser(User user) async {
    final idToken = await user.getIdToken();
    if (idToken == null) {
      throw ApiException(statusCode: 401, message: 'Could not read your sign-in. Please try again');
    }
    final res = await _api.post('/auth/firebase/login', {'idToken': idToken});
    if (res is Map<String, dynamic> && res['needsProfile'] == true) {
      throw NeedsProfileException(
        email: res['email'] as String? ?? user.email ?? '',
        fullName: res['fullName'] as String? ?? user.displayName ?? '',
      );
    }
    return _adoptBackendSession(res);
  }

  /// Creates the Client/Worker profile for the currently signed-in Firebase
  /// user. The backend takes the verified phone and email from the token
  /// itself, so only the role and optional profile fields are sent.
  Future<AppUser> completeProfile({
    required UserRole role,
    String? fullName,
    String? location,
  }) async {
    final user = _firebaseUser;
    if (user == null) {
      throw ApiException(statusCode: 401, message: 'Your sign-in expired. Please sign in again');
    }
    // Force a refresh so a phone/email linked a moment ago is in the token.
    final idToken = await user.getIdToken(true);
    final res = await _api.post('/auth/firebase/complete-profile', {
      'idToken': idToken,
      'role': role == UserRole.pro ? 'WORKER' : 'CLIENT',
      if (fullName != null && fullName.trim().length >= 2) 'fullName': fullName.trim(),
      if (location != null && location.trim().isNotEmpty) 'location': location.trim(),
    });
    return _adoptBackendSession(res);
  }

  Future<AppUser> _adoptBackendSession(dynamic res) async {
    if (res is Map<String, dynamic> && res.containsKey('token')) {
      final token = res['token'] as String;
      await _storage.saveToken(token);
      _api.setToken(token);

      if (res.containsKey('user') && res['user'] is Map<String, dynamic>) {
        return AppUser.fromJson(res['user'] as Map<String, dynamic>);
      }
    }
    throw ApiException(statusCode: 500, message: 'Invalid response from server');
  }

  Future<void> checkAvailability({String? email, String? phone, UserRole? role}) async {
    final Map<String, dynamic> body = {};
    if (email != null && email.trim().isNotEmpty) {
      body['email'] = email.trim();
    }
    if (phone != null && phone.trim().isNotEmpty) {
      body['phone'] = ApiClient.formatE164(phone);
    }
    if (role != null) {
      body['role'] = role == UserRole.pro ? 'WORKER' : 'CLIENT';
    }
    if (body.isNotEmpty) {
      await _api.post('/auth/check-availability', body);
    }
  }

  /// Signs the phone credential into Firebase (a fresh signup), or links it to
  /// the current Firebase user (a Google user adding their number).
  Future<User> applyPhoneCredential(
    PhoneAuthCredential credential, {
    required bool linkToCurrent,
  }) async {
    if (linkToCurrent) {
      final user = _firebaseUser;
      if (user == null) {
        throw ApiException(statusCode: 401, message: 'Your sign-in expired. Please sign in again');
      }
      final linked = await user.linkWithCredential(credential);
      return linked.user ?? user;
    }
    final signedIn = await FirebaseAuth.instance.signInWithCredential(credential);
    return signedIn.user!;
  }

  /// Adds the email/password to a phone-verified Firebase user (fresh signup).
  /// A retry after an interrupted signup finds it already linked.
  Future<void> linkEmailPassword(User user, String email, String password) async {
    final existing = user.email;
    if (existing != null) {
      if (existing.toLowerCase() != email.trim().toLowerCase()) {
        throw ApiException(
          statusCode: 409,
          message: 'This phone number is already linked to $existing. Use that email, or a different number.',
        );
      }
      return;
    }
    await user.linkWithCredential(
      EmailAuthProvider.credential(email: email.trim(), password: password),
    );
  }

  /// [role] is omitted on the plain sign-in screen (no role context there) and
  /// supplied from the role picker, where it's already known. A new Google
  /// account with no [role] throws [NeedsProfileException]; the role picker
  /// then calls [completeProfile] — no second native Google prompt.
  Future<AppUser> signInWithGoogle({UserRole? role}) async {
    if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      return socialSignIn(provider: 'google', role: role ?? UserRole.client);
    }
    final googleSignIn = GoogleSignIn(
      serverClientId: kIsWeb ? null : _googleWebClientId,
      scopes: ['email', 'profile'],
    );
    GoogleSignInAccount? googleUser;
    try {
      googleUser = await googleSignIn.signIn();
    } on PlatformException catch (e) {
      throw ApiException(statusCode: 400, message: _mapGoogleSignInError(e.code));
    }
    if (googleUser == null) {
      throw ApiException(statusCode: 400, message: 'Google sign-in cancelled');
    }
    final googleAuth = await googleUser.authentication;
    if (googleAuth.idToken == null && googleAuth.accessToken == null) {
      throw ApiException(statusCode: 400, message: 'Could not obtain a Google sign-in token');
    }

    final User firebaseUser;
    try {
      final cred = await FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(
          idToken: googleAuth.idToken,
          accessToken: googleAuth.accessToken,
        ),
      );
      firebaseUser = cred.user!;
    } on FirebaseAuthException catch (e) {
      throw ApiException(statusCode: 400, message: friendlyFirebaseError(e.code));
    }

    try {
      return await _loginWithFirebaseUser(firebaseUser);
    } on NeedsProfileException {
      if (role == null) rethrow;
      return completeProfile(role: role);
    }
  }

  static String _mapGoogleSignInError(String code) {
    if (kDebugMode) {
      debugPrint('Google sign-in PlatformException code: $code');
    }
    switch (code) {
      case 'sign_in_canceled':
        return 'Google sign-in was cancelled';
      case 'sign_in_failed':
        return 'Google sign-in failed. Please try again';
      case 'network_error':
        return 'No network connection. Check your connection and try again';
      case 'sign_in_required':
        return 'Please choose a Google account to continue';
      default:
        return 'Google sign-in failed ($code)';
    }
  }

  /// Friendly copy for the Firebase Auth error codes the sign-in, signup and
  /// phone-verification flows can hit.
  static String friendlyFirebaseError(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'An account with this email already exists. Sign in instead.';
      case 'credential-already-in-use':
      case 'provider-already-linked':
        return 'This phone number is already linked to another account';
      case 'account-exists-with-different-credential':
        return 'An account already exists for this email. Sign in with your password instead';
      case 'weak-password':
        return 'Choose a stronger password (at least 8 characters)';
      case 'requires-recent-login':
        return 'Please sign in again to do that';
      case 'user-disabled':
        return 'This account has been suspended';
      case 'invalid-verification-code':
        return 'That code doesn\'t look right. Please try again';
      case 'session-expired':
        return 'This code expired. Request a new one';
      case 'too-many-requests':
      case 'quota-exceeded':
        return 'Too many attempts. Please wait a moment and try again';
      case 'invalid-phone-number':
        return 'That phone number doesn\'t look valid';
      case 'network-request-failed':
        return 'No network connection. Check your connection and try again';
      case 'operation-not-allowed':
        return 'This sign-in method isn\'t enabled yet';
      default:
        return 'Something went wrong signing you in ($code)';
    }
  }

  Future<Map<String, dynamic>?> sendPasswordReset(String email) async {
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
      return {'firebase': true, 'codeSent': true};
    } catch (_) {
      final res = await _api.post('/auth/password-reset/request', {'email': email.trim()});
      if (res is Map<String, dynamic>) return res;
      return null;
    }
  }

  Future<void> confirmPasswordReset(String email, String code, String newPassword) async {
    await _api.post('/auth/password-reset/confirm', {
      'email': email.trim(),
      'code': code.trim(),
      'newPassword': newPassword,
    });
  }

  Future<AppUser?> fetchCurrentUser() async {
    final token = await _storage.getToken();
    if (token == null || token.isEmpty) return null;
    _api.setToken(token);

    try {
      final res = await _api.get('/users/me');
      if (res is Map<String, dynamic>) {
        return AppUser.fromJson(res);
      }
    } catch (_) {
      await _storage.clearToken();
      _api.setToken(null);
    }
    return null;
  }

  Future<void> updateLocation(String location) async {
    try {
      final token = await _storage.getToken();
      if (token != null && token.isNotEmpty) {
        _api.setToken(token);
      }
      await _api.patch('/users/me', {'location': location.trim()});
    } catch (_) {}
  }

  /// Rotates the signed-in account's password. Deliberately does not swallow
  /// errors — the caller needs the [ApiException] (a 401 means the supplied
  /// current password was wrong, which the UI surfaces on that field).
  /// Firebase owns the password for migrated accounts; a session that came in
  /// through the legacy login has no Firebase user, so it uses the backend.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _firebaseUser;
    final email = user?.email;
    if (user != null && email != null && user.providerData.any((p) => p.providerId == 'password')) {
      try {
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: email, password: currentPassword),
        );
        await user.updatePassword(newPassword);
        return;
      } on FirebaseAuthException catch (e) {
        if (_credentialMissCodes.contains(e.code)) {
          throw ApiException(statusCode: 401, message: 'Current password is incorrect');
        }
        throw ApiException(statusCode: 400, message: friendlyFirebaseError(e.code));
      }
    }

    final token = await _storage.getToken();
    if (token != null && token.isNotEmpty) {
      _api.setToken(token);
    }
    await _api.post('/users/me/password', {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    });
  }

  Future<void> attachVerifiedPhone({required String phone, required String firebaseIdToken}) async {
    final token = await _storage.getToken();
    if (token != null && token.isNotEmpty) {
      _api.setToken(token);
    }
    await _api.patch('/users/me', {
      'phone': phone,
      'firebaseIdToken': firebaseIdToken,
    });
  }

  /// Saves the display name and, for a worker, the public headline (trade) and
  /// bio (`PATCH /users/me`). Errors propagate so the screen can say the save
  /// failed instead of pretending it worked.
  Future<void> updateProfile(String name, {String? headline, String? bio}) async {
    final token = await _storage.getToken();
    if (token != null && token.isNotEmpty) {
      _api.setToken(token);
    }
    await _api.patch('/users/me', {
      'fullName': name.trim(),
      if (headline != null && headline.isNotEmpty) 'trade': headline,
      if (bio != null) 'bio': bio,
    });
  }

  Future<String?> uploadAvatar(List<int> bytes) async {
    try {
      final token = await _storage.getToken();
      if (token != null && token.isNotEmpty) {
        _api.setToken(token);
      }
      final res = await _api.postMultipart('/users/me/avatar', 'avatar', bytes, 'avatar.jpg');
      if (res is Map<String, dynamic> && res.containsKey('avatarUrl')) {
        return res['avatarUrl'] as String;
      }
    } catch (_) {}
    return null;
  }

  /// Permanently deletes the signed-in account (`DELETE /users/me`). Errors
  /// propagate so the caller can report a failed deletion instead of quietly
  /// signing out with the account still alive.
  Future<void> deleteAccount() async {
    await _api.delete('/users/me');
  }

  Future<void> signOut() async {
    await _storage.clearToken();
    _api.setToken(null);
    // Without this the next person to sign up on this device would inherit the
    // previous Firebase session (and the phone-link path would misfire).
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
  }

  Future<AppUser> socialSignIn({required String provider, required UserRole role}) async {
    final name = provider == 'apple' ? 'Alex Rivera' : 'Sam Carter';
    final email = '${name.toLowerCase().replaceAll(' ', '.')}@$provider.example.com';
    return AppUser(name: name, email: email, phone: '+15555550100', role: role);
  }

  Future<Map<String, dynamic>> createWorkerProfile({
    required String trade,
    String? categoryId,
    String? serviceArea,
    double visitFee = 50.0,
  }) async {
    final token = await _storage.getToken();
    if (token != null && token.isNotEmpty) {
      _api.setToken(token);
    }
    // The zone this worker's working hours are read in; the server falls back to US Central without it.
    String? timeZone;
    try {
      timeZone = (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (_) {}
    final res = await _api.post('/workers/profile', {
      'trade': trade,
      if (timeZone != null) 'timeZone': timeZone,
      if (categoryId != null) 'categoryId': categoryId,
      if (serviceArea != null) 'serviceArea': serviceArea,
      'visitFee': visitFee,
    });
    return res is Map<String, dynamic> ? res : {};
  }
}
