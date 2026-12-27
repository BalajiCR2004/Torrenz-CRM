import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';

class AuthState {
  final bool isAuthenticated;
  final bool isLoading;
  final String? error;
  final Map<String, dynamic>? user;

  const AuthState({
    this.isAuthenticated = false,
    this.isLoading = false,
    this.error,
    this.user,
  });

  AuthState copyWith({bool? isAuthenticated, bool? isLoading, String? error, Map<String, dynamic>? user}) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      user: user ?? this.user,
    );
  }
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() => const AuthState();

  Future<void> checkSession() async {
    final storage = ref.read(tokenStorageProvider);
    final token = await storage.getAccessToken();
    if (token == null || token.isEmpty) {
      state = const AuthState(isAuthenticated: false);
      return;
    }
    try {
      final res = await ref.read(dioProvider).get('/auth/me/');
      state = AuthState(isAuthenticated: true, user: res.data);
    } catch (_) {
      await storage.clear();
      state = const AuthState(isAuthenticated: false);
    }
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final dio = ref.read(dioProvider);
      final res = await dio.post('/auth/login/', data: {'email': email, 'password': password});
      await ref.read(tokenStorageProvider).saveTokens(
            access: res.data['access'],
            refresh: res.data['refresh'],
          );
      final me = await dio.get('/auth/me/');
      state = AuthState(isAuthenticated: true, isLoading: false, user: me.data);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Login failed. Check credentials and server URL.');
      return false;
    }
  }

  Future<void> logout() async {
    await ref.read(tokenStorageProvider).clear();
    state = const AuthState(isAuthenticated: false);
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);
