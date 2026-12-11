import 'dart:async';

import 'package:dio/dio.dart';

import 'token_storage.dart';

/// Dio interceptor that injects Bearer tokens and coordinates single-flight
/// refresh rotation across concurrent 401 responses.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required TokenStorage tokenStorage,
    required Dio refreshClient,
    required Dio retryClient,
    this.onSessionExpired,
  })  : _tokenStorage = tokenStorage,
        _refreshClient = refreshClient,
        _retryClient = retryClient;

  static const String _retriedFlag = 'fitcore_auth_retried';

  final TokenStorage _tokenStorage;
  final Dio _refreshClient;
  final Dio _retryClient;
  final void Function()? onSessionExpired;

  Completer<String?>? _refreshCompleter;

  bool _isPublicAuthPath(String path) {
    return path.endsWith('/auth/google') || path.endsWith('/auth/refresh');
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isPublicAuthPath(options.path) &&
        !options.headers.containsKey('Authorization')) {
      final token = await _tokenStorage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final options = err.requestOptions;

    if (statusCode != 401 ||
        _isPublicAuthPath(options.path) ||
        options.extra[_retriedFlag] == true) {
      handler.next(err);
      return;
    }

    final failedAuthHeader = options.headers['Authorization'] as String?;
    final newAccessToken = await _obtainFreshAccessToken(failedAuthHeader);

    if (newAccessToken == null || newAccessToken.isEmpty) {
      handler.next(err);
      return;
    }

    final retryOptions = options.copyWith(
      headers: <String, dynamic>{
        ...options.headers,
        'Authorization': 'Bearer $newAccessToken',
      },
      extra: <String, dynamic>{
        ...options.extra,
        _retriedFlag: true,
      },
    );

    try {
      final response = await _retryClient.fetch<dynamic>(retryOptions);
      handler.resolve(response);
    } on DioException catch (retryErr) {
      handler.next(retryErr);
    }
  }

  Future<String?> _obtainFreshAccessToken(String? failedAuthHeader) async {
    // If another request is already refreshing, await the same single-flight future.
    final activeCompleter = _refreshCompleter;
    if (activeCompleter != null) {
      return activeCompleter.future;
    }

    // Lock single-flight synchronously before any await yields to the event loop.
    final completer = Completer<String?>();
    _refreshCompleter = completer;

    try {
      // Check if an earlier refresh already rotated the access token while in flight.
      final currentAccess = await _tokenStorage.readAccessToken();
      if (currentAccess != null &&
          currentAccess.isNotEmpty &&
          failedAuthHeader != null &&
          failedAuthHeader != 'Bearer $currentAccess') {
        completer.complete(currentAccess);
        return currentAccess;
      }

      final refreshToken = await _tokenStorage.readRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        await _expireSession();
        completer.complete(null);
        return null;
      }

      final response = await _refreshClient.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: <String, dynamic>{'refresh_token': refreshToken},
      );

      final data = response.data;
      final newAccess = data?['access_token'] as String?;
      final newRefresh = data?['refresh_token'] as String?;

      if (newAccess == null ||
          newAccess.isEmpty ||
          newRefresh == null ||
          newRefresh.isEmpty) {
        await _expireSession();
        completer.complete(null);
        return null;
      }

      await _tokenStorage.saveTokens(
        accessToken: newAccess,
        refreshToken: newRefresh,
      );
      completer.complete(newAccess);
      return newAccess;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 || e.response?.statusCode == 400) {
        await _expireSession();
      }
      if (!completer.isCompleted) {
        completer.complete(null);
      }
      return null;
    } catch (_) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
      return null;
    } finally {
      if (identical(_refreshCompleter, completer)) {
        _refreshCompleter = null;
      }
    }
  }

  Future<void> _expireSession() async {
    await _tokenStorage.clearTokens();
    onSessionExpired?.call();
  }
}
