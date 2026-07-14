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
