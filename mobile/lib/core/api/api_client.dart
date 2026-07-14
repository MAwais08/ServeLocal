import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/api/auth_interceptor.dart';

// Android emulator's alias for the host machine's localhost. iOS simulator
// and physical devices need a different value passed via --dart-define.
const _defaultBaseUrl = 'http://10.0.2.2:3000/api';

final apiClientProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: const String.fromEnvironment('API_BASE_URL', defaultValue: _defaultBaseUrl),
    ),
  );
  dio.interceptors.add(AuthInterceptor(ref));
  return dio;
});
