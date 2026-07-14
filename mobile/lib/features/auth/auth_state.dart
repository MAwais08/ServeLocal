import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/storage/token_storage.dart';

class AuthState {
  const AuthState({required this.isChecking, this.token});

  final bool isChecking;
  final String? token;

  bool get isLoggedIn => !isChecking && token != null;

  static const initial = AuthState(isChecking: true);
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() => AuthState.initial;

  Future<void> checkStoredSession() async {
    final storage = ref.read(tokenStorageProvider);
    final token = await storage.readToken();
    state = AuthState(isChecking: false, token: token);
  }

  Future<void> signIn(String token) async {
    final storage = ref.read(tokenStorageProvider);
    await storage.writeToken(token);
    state = AuthState(isChecking: false, token: token);
  }

  Future<void> signOut() async {
    final storage = ref.read(tokenStorageProvider);
    await storage.clearToken();
    state = const AuthState(isChecking: false, token: null);
  }
}

final authNotifierProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);
