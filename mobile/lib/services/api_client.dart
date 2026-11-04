import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final dynamic details;

  ApiException({
    required this.statusCode,
    required this.message,
    this.details,
  });

  // Screens show caught errors via toString(); keep it human-readable (the code is in [statusCode]).
  @override
  String toString() => message;
}

/// Thrown by [AuthService.signIn] when the email/password pair matches an
/// account in both the Client and Worker tables — the caller must ask the
/// user which one they meant and resubmit with an explicit role.
class NeedsRoleChoiceException implements Exception {}

/// Thrown when Firebase has verified who the caller is but no ServLocal
/// Client/Worker profile exists for them yet (a brand-new Google user, or a
/// signup interrupted before its profile was created). The caller shows the
/// role picker, which then calls [AuthService.completeProfile] — the Firebase
/// user is still signed in, so no token needs to be carried along.
class NeedsProfileException implements Exception {
  NeedsProfileException({required this.email, required this.fullName});

  final String email;
  final String fullName;
}

class ApiClient {
  static String? _sharedToken;

  static void setSharedToken(String? t) {
    _sharedToken = t;
  }

  static String? get sharedToken => _sharedToken;

  /// Called when the server refuses the session itself: the token expired, or
  /// an admin suspended/deleted the account. Wrong-credential 401s on login
  /// have different messages and never trigger it.
  static void Function()? onSessionRejected;
  static const _sessionRejectedMessages = {
    'Invalid or expired token',
    'This account is suspended or no longer exists',
  };

  static const String liveApiUrl = 'https://servelocal-production-397.up.railway.app/api';

  static String get defaultBaseUrl {
    const override = String.fromEnvironment('API_BASE_URL');
    if (override.isNotEmpty) return override;
    if (kReleaseMode) return liveApiUrl;
    if (kIsWeb) return 'http://localhost:4000/api';
    if (Platform.isAndroid) return 'http://10.0.2.2:4000/api';
    return 'http://localhost:4000/api';
  }

  String baseUrl;
  String? _token;

  String? get token => _token ?? _sharedToken;

  ApiClient({String? baseUrl, String? token})
      : baseUrl = baseUrl ??
            const String.fromEnvironment('API_BASE_URL', defaultValue: '')
                .replaceAll(RegExp(r'/$'), '')
                .ifEmpty(defaultBaseUrl),
        _token = token {
    if (token != null) {
      _sharedToken = token;
    }
  }

  void setToken(String? newToken) {
    _token = newToken;
    _sharedToken = newToken;
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null && token!.isNotEmpty)
          'Authorization': 'Bearer $token',
      };

  Future<dynamic> get(String path) async {
    final url = Uri.parse('$baseUrl$path');
    try {
      final response = await http.get(url, headers: _headers);
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(statusCode: 0, message: 'Unable to connect to server. Please check network connection.');
    } on http.ClientException catch (e) {
      throw ApiException(statusCode: 0, message: e.message.isNotEmpty ? e.message : 'Network error');
    }
  }

  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    final url = Uri.parse('$baseUrl$path');
    try {
      final response = await http.post(
        url,
        headers: _headers,
        body: jsonEncode(body),
      );
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(statusCode: 0, message: 'Unable to connect to server. Please check network connection.');
    } on http.ClientException catch (e) {
      throw ApiException(statusCode: 0, message: e.message.isNotEmpty ? e.message : 'Network error');
    }
  }

  Future<dynamic> patch(String path, Map<String, dynamic> body) async {
    final url = Uri.parse('$baseUrl$path');
    try {
      final response = await http.patch(
        url,
        headers: _headers,
        body: jsonEncode(body),
      );
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(statusCode: 0, message: 'Unable to connect to server. Please check network connection.');
    } on http.ClientException catch (e) {
      throw ApiException(statusCode: 0, message: e.message.isNotEmpty ? e.message : 'Network error');
    }
  }

  Future<dynamic> delete(String path, {Map<String, dynamic>? body}) async {
    final url = Uri.parse('$baseUrl$path');
    try {
      final response = await http.delete(url, headers: _headers, body: body == null ? null : jsonEncode(body));
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(statusCode: 0, message: 'Unable to connect to server. Please check network connection.');
    } on http.ClientException catch (e) {
      throw ApiException(statusCode: 0, message: e.message.isNotEmpty ? e.message : 'Network error');
    }
  }

  Future<dynamic> postMultipart(
    String path,
    String fieldName,
    List<int> bytes,
    String filename,
  ) async {
    final url = Uri.parse('$baseUrl$path');
    try {
      final request = http.MultipartRequest('POST', url);
      if (token != null && token!.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      request.files.add(
        http.MultipartFile.fromBytes(
          fieldName,
          bytes,
          filename: filename,
        ),
      );
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(statusCode: 0, message: 'Unable to connect to server. Please check network connection.');
    } on http.ClientException catch (e) {
      throw ApiException(statusCode: 0, message: e.message.isNotEmpty ? e.message : 'Network error');
    }
  }

  static String formatE164(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (phone.startsWith('+')) return phone;
    if (digits.length == 10) return '+1$digits';
    if (digits.length == 11 && digits.startsWith('1')) return '+$digits';
    return '+1$digits';
  }

  dynamic _handleResponse(http.Response response) {
    dynamic jsonBody;
    try {
      if (response.body.isNotEmpty) {
        jsonBody = jsonDecode(response.body);
      }
    } catch (_) {
      jsonBody = response.body;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return jsonBody;
    }

    String message = 'API Error';
    if (jsonBody is Map<String, dynamic>) {
      if (jsonBody['error'] is String) {
        message = jsonBody['error'];
      } else if (jsonBody['error'] is Map<String, dynamic>) {
        final errMap = jsonBody['error'] as Map<String, dynamic>;
        final firstKey = errMap.keys.firstOrNull;
        if (firstKey != null && errMap[firstKey] is List && (errMap[firstKey] as List).isNotEmpty) {
          message = '$firstKey: ${(errMap[firstKey] as List).first}';
        }
      } else if (jsonBody['message'] is String) {
        message = jsonBody['message'];
      }
    }

    if (response.statusCode == 401 && _sessionRejectedMessages.contains(message)) {
      onSessionRejected?.call();
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: message,
      details: jsonBody,
    );
  }
}

extension _StringExt on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
