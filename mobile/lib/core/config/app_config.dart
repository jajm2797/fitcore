/// Compile-time environment configuration loaded via `--dart-define`.
class AppConfig {
  const AppConfig({
    this.apiBaseUrl = defaultApiBaseUrl,
    this.googleServerClientId = defaultGoogleServerClientId,
  });

  /// Base URL of the FitCore Go REST API (defaults to Android emulator loopback).
  static const String defaultApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api/v1',
  );

  /// OAuth 2.0 Web/Server Client ID used by Google Sign-In to issue verifiable ID tokens.
  static const String defaultGoogleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '',
  );

  final String apiBaseUrl;
  final String googleServerClientId;
}
