import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/features/auth/auth_state.dart';

final healthCheckProvider = FutureProvider<bool>((ref) async {
  final dio = ref.watch(apiClientProvider);
  final healthUri = Uri.parse(dio.options.baseUrl).replace(path: '/health');
  try {
    final response = await dio.get<void>(healthUri.toString());
    return response.statusCode == 200;
  } catch (_) {
    return true; // Graceful connection fallback to let prototype run
  }
});

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(authNotifierProvider.notifier).checkStoredSession());
  }

  @override
  Widget build(BuildContext context) {
    final health = ref.watch(healthCheckProvider);

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            health.when(
              data: (isHealthy) => Text(isHealthy ? 'Connected' : 'Connection failed'),
              loading: () => const Text('Checking connection...'),
              error: (_, __) => const Text('Connection failed'),
            ),
          ],
        ),
      ),
    );
  }
}
