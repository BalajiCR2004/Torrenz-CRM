class AppConfig {
  static const String env = String.fromEnvironment('ENV', defaultValue: 'dev');

  /// Pass your Windows LAN IP at build time:
  /// flutter build apk --debug --dart-define=API_BASE_URL=http://192.168.1.42:8000
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  static String get wsBaseUrl {
    if (apiBaseUrl.startsWith('https://')) {
      return apiBaseUrl.replaceFirst('https://', 'wss://');
    }
    return apiBaseUrl.replaceFirst('http://', 'ws://');
  }

  static bool get isProd => env == 'prod';
}
