import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';
import '../config/runtime_env_config.dart';
import '../storage/token_storage.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

final baseUrlProvider = NotifierProvider<BaseUrlNotifier, String>(BaseUrlNotifier.new);

class BaseUrlNotifier extends Notifier<String> {
  @override
  String build() {
    _loadSaved();
    return AppConfig.apiBaseUrl;
  }

  Future<void> _loadSaved() async {
    final saved = await ref.read(tokenStorageProvider).getBaseUrl();
    if (saved != null && saved.trim().isNotEmpty) {
      state = _normalize(saved);
    }
  }

  Future<void> setUrl(String url) async {
    final normalized = _normalize(url);
    await ref.read(tokenStorageProvider).saveBaseUrl(normalized);
    state = normalized;
  }

  Future<void> reset() async {
    await ref.read(tokenStorageProvider).clearBaseUrl();
    state = AppConfig.apiBaseUrl;
  }

  String _normalize(String url) {
    var u = url.trim();
    if (u.endsWith('/')) u = u.substring(0, u.length - 1);
    return u;
  }
}

final wsBaseUrlProvider = Provider<String>((ref) {
  final api = ref.watch(baseUrlProvider);
  if (api.startsWith('https://')) return api.replaceFirst('https://', 'wss://');
  return api.replaceFirst('http://', 'ws://');
});

final dioProvider = Provider<Dio>((ref) {
  final storage = ref.watch(tokenStorageProvider);
  final baseUrl = ref.watch(baseUrlProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: '$baseUrl/api',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'Content-Type': 'application/json'},
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await storage.getAccessToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        // Attach encrypted device-local env values per request; never stored on backend.
        await ref.read(runtimeEnvProvider.notifier).ensureLoaded();
        final envHeaders = ref.read(runtimeEnvProvider).toHeaders();
        if (envHeaders.isNotEmpty) {
          options.headers.addAll(envHeaders);
        }
        handler.next(options);
      },
    ),
  );

  return dio;
});
