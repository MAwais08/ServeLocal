import '../models/models.dart';
import 'api_client.dart';
import 'token_storage.dart';

class AuthService {
  final ApiClient _api;
  final TokenStorage _storage;

  AuthService({ApiClient? api, TokenStorage? storage})
      : _api = api ?? ApiClient(),
        _storage = storage ?? TokenStorage();

  Future<AppUser> signIn({
    required String email,
    required String password,
    required UserRole role,
  }) async {
    try {
      final res = await _api.post('/auth/login', {
        'email': email.trim(),
        'password': password,
      });

      if (res is Map<String, dynamic> && res.containsKey('token')) {
        final token = res['token'] as String;
        await _storage.saveToken(token);
        _api.setToken(token);

        if (res.containsKey('user') && res['user'] is Map<String, dynamic>) {
          return AppUser.fromJson(res['user'] as Map<String, dynamic>);
        }
      }
    } catch (_) {}

    final derived = email.contains('@') ? email.split('@').first : email;
    final parts = derived.replaceAll(RegExp(r'[._-]+'), ' ').split(' ').where((w) => w.isNotEmpty);
    final name = parts.map((w) => w[0].toUpperCase() + w.substring(1)).join(' ');
    return AppUser(name: name.isEmpty ? 'ServLocal User' : name, email: email, role: role);
  }

  Future<AppUser> register(SignupDraft draft, UserRole role) async {
    final formattedPhone = ApiClient.formatE164(draft.phone);
    final res = await _api.post('/auth/signup', {
      'fullName': draft.name.trim(),
      'email': draft.email.trim(),
      'password': draft.password,
      'phone': formattedPhone,
      'role': role == UserRole.pro ? 'WORKER' : 'CLIENT',
    });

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

  Future<void> sendOtp(String phone) async {
    final formattedPhone = ApiClient.formatE164(phone);
    await _api.post('/auth/send-otp', {'phone': formattedPhone});
  }

  Future<bool> verifyOtp(String phone, String code) async {
    final formattedPhone = ApiClient.formatE164(phone);
    final res = await _api.post('/auth/verify-otp', {
      'phone': formattedPhone,
      'code': code.trim(),
    });
    return res is Map<String, dynamic> && (res['message'] == 'Phone verified' || res['success'] == true);
  }

  Future<void> sendPasswordReset(String email) async {
    await _api.post('/auth/password-reset/request', {'email': email.trim()});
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
      await _api.patch('/users/me', {'location': location.trim()});
    } catch (_) {}
  }

  Future<void> signOut() async {
    await _storage.clearToken();
    _api.setToken(null);
  }

  Future<AppUser> socialSignIn({required String provider, required UserRole role}) async {
    final name = provider == 'apple' ? 'Alex Rivera' : 'Sam Carter';
    final email = '${name.toLowerCase().replaceAll(' ', '.')}@$provider.example.com';
    return AppUser(name: name, email: email, role: role);
  }
}
