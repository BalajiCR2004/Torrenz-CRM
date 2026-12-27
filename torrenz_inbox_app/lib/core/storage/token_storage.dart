import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  static const _accessKey = 'torrenz_access_token';
  static const _refreshKey = 'torrenz_refresh_token';
  static const _baseUrlKey = 'torrenz_base_url';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<void> saveBaseUrl(String url) => _storage.write(key: _baseUrlKey, value: url);
  Future<String?> getBaseUrl() => _storage.read(key: _baseUrlKey);
  Future<void> clearBaseUrl() => _storage.delete(key: _baseUrlKey);

  Future<void> saveTokens({required String access, required String refresh}) async {
    await _storage.write(key: _accessKey, value: access);
    await _storage.write(key: _refreshKey, value: refresh);
  }

  Future<String?> getAccessToken() => _storage.read(key: _accessKey);
  Future<String?> getRefreshToken() => _storage.read(key: _refreshKey);

  Future<void> clear() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }
}
