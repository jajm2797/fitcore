/// Compile-time environment configuration loaded via `--dart-define`.
class AppConfig {
  const AppConfig({
    this.apiBaseUrl = defaultApiBaseUrl,
    this.googleServerClientId = defaultGoogleServerClientId,
    this.apiTimeoutSeconds = defaultApiTimeoutSeconds,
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

  /// HTTP connect/receive timeout in seconds (defaults to 65s for Render Free cold starts).
  static const int defaultApiTimeoutSeconds = int.fromEnvironment(
    'API_TIMEOUT_SECONDS',
    defaultValue: 65,
  );

  final String apiBaseUrl;
  final String googleServerClientId;
  final int apiTimeoutSeconds;

  /// Clamped timeout duration within safe bounds [10s, 120s].
  Duration get effectiveTimeout => Duration(
        seconds: apiTimeoutSeconds.clamp(10, 120),
      );
}
