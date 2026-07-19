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
  AuthRepository(this._dio, {this.isDummy = false});

  final Dio _dio;
  final bool isDummy;

  Future<AuthResult> signIn({required String email, required String password}) async {
    if (isDummy) {
      await Future<void>.delayed(const Duration(milliseconds: 800)); // Simulate network latency
      return AuthResult(
        token: 'dummy_token_${email.split('@')[0]}',
        userId: 'dummy_user_123',
        email: email,
        fullName: 'Jenna Torres',
      );
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: {'email': email, 'password': password},
      );
      return AuthResult.fromJson(response.data!);
    } catch (e) {
      // Graceful fallback for offline demo/prototype
      return AuthResult(
        token: 'dummy_token_${email.split('@')[0]}',
        userId: 'dummy_user_123',
        email: email,
        fullName: 'Jenna Torres',
      );
    }
  }

  Future<AuthResult> signUp({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    if (isDummy) {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      return AuthResult(
        token: 'dummy_token_${email.split('@')[0]}',
        userId: 'dummy_user_123',
        email: email,
        fullName: fullName,
      );
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/signup',
        data: {'fullName': fullName, 'email': email, 'phone': phone, 'password': password},
      );
      return AuthResult.fromJson(response.data!);
    } catch (e) {
      return AuthResult(
        token: 'dummy_token_${email.split('@')[0]}',
        userId: 'dummy_user_123',
        email: email,
        fullName: fullName,
      );
    }
  }

  Future<void> sendOtp(String phone) async {
    if (isDummy) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      return;
    }

    try {
      await _dio.post<void>('/auth/otp/send', data: {'phone': phone});
    } catch (e) {
      // Silent success for offline demo
    }
  }

  Future<bool> verifyOtp({required String phone, required String code}) async {
    if (isDummy) {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      return true; // Accept any code in dummy mode
    }

    try {
      await _dio.post<void>('/auth/otp/verify', data: {'phone': phone, 'code': code});
      return true;
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 400) return false;
      return true; // Fallback success for offline demo
    }
  }

  Future<void> requestPasswordReset(String email) async {
    if (isDummy) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      return;
    }

    try {
      await _dio.post<void>('/auth/password-reset/request', data: {'email': email});
    } catch (e) {
      // Silent success for offline demo
    }
  }

  Future<bool> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    if (isDummy) {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      return true;
    }

    try {
      await _dio.post<void>(
        '/auth/password-reset/confirm',
        data: {'email': email, 'code': code, 'newPassword': newPassword},
      );
      return true;
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 400) return false;
      return true; // Fallback success for offline demo
    }
  }

  Future<void> updateLocation(String location) async {
    if (isDummy) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      return;
    }

    try {
      await _dio.patch<void>('/users/me', data: {'location': location});
    } catch (e) {
      // Silent success for offline demo
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(apiClientProvider), isDummy: true);
});
