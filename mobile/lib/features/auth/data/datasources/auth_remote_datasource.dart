import 'package:dio/dio.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/dio_error_mapper.dart';
import '../models/auth_models.dart';

/// Abstraction around the native Google Sign-In SDK so unit tests can stub ID token retrieval.
abstract interface class GoogleIdTokenProvider {
  Future<String> fetchIdToken();
  Future<void> signOut();
}

/// Production [GoogleIdTokenProvider] powered by `google_sign_in` v7.
class NativeGoogleIdTokenProvider implements GoogleIdTokenProvider {
  NativeGoogleIdTokenProvider({
    required String serverClientId,
    GoogleSignIn? googleSignIn,
  })  : _serverClientId = serverClientId,
        _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  final String _serverClientId;
  final GoogleSignIn _googleSignIn;
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    await _googleSignIn.initialize(
      serverClientId: _serverClientId.trim().isEmpty ? null : _serverClientId.trim(),
    );
    _initialized = true;
  }

  @override
  Future<String> fetchIdToken() async {
    await _ensureInitialized();
    try {
      final account = await _googleSignIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const ApiException(
          code: 'missing_google_id_token',
          message:
              'Google no devolvió un ID Token verificable. Verifica la configuración de GOOGLE_SERVER_CLIENT_ID.',
        );
      }
      return idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthCancelledException();
      }
      throw ApiException(
        code: e.code.name,
        message: e.description ??
            'No fue posible completar la autenticación con Google.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    if (!_initialized) return;
    try {
      await _googleSignIn.signOut();
    } catch (_) {
      // Ignore native Google sign-out errors so local JWT cleanup always completes.
    }
  }
}

/// Remote HTTP data source for `/auth/*` and `/users/me` endpoints.
abstract interface class AuthRemoteDataSource {
  Future<AuthSessionModel> authenticateWithGoogle(String idToken);
  Future<AuthUserModel> getCurrentUser();
}

/// Dio implementation of [AuthRemoteDataSource].
class DioAuthRemoteDataSource implements AuthRemoteDataSource {
  const DioAuthRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<AuthSessionModel> authenticateWithGoogle(String idToken) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/google',
        data: <String, dynamic>{'id_token': idToken},
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return AuthSessionModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<AuthUserModel> getCurrentUser() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/users/me');
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return AuthUserModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
