import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';

import '../../features/anthropometry/data/datasources/anthropometry_remote_datasource.dart';
import '../../features/anthropometry/data/repositories/anthropometry_repository_impl.dart';
import '../../features/anthropometry/domain/repositories/anthropometry_repository.dart';
import '../../features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import '../../features/anthropometry/presentation/bloc/onboarding_bloc.dart';
import '../../features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import '../../features/auth/data/datasources/auth_remote_datasource.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/auth_usecases.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../network/auth_interceptor.dart';
import '../network/token_storage.dart';
import 'app_config.dart';

/// Global service locator instance.
final GetIt sl = GetIt.instance;

/// Registers core networking, storage, repositories, use cases, and BLoCs.
Future<void> initDependencies({AppConfig config = const AppConfig()}) async {
  if (sl.isRegistered<AppConfig>()) {
    await sl.reset();
  }

  sl.registerSingleton<AppConfig>(config);
  sl.registerLazySingleton<FlutterSecureStorage>(
    () => const FlutterSecureStorage(),
  );
  sl.registerLazySingleton<TokenStorage>(
    () => SecureTokenStorage(sl<FlutterSecureStorage>()),
  );

  BaseOptions buildBaseOptions() => BaseOptions(
        baseUrl: config.apiBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 12),
        sendTimeout: const Duration(seconds: 10),
        headers: const <String, dynamic>{
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

  // Dedicated un-intercepted client used exclusively for /auth/refresh calls.
  final refreshDio = Dio(buildBaseOptions());
  final apiDio = Dio(buildBaseOptions());

  apiDio.interceptors.add(
    AuthInterceptor(
      tokenStorage: sl<TokenStorage>(),
      refreshClient: refreshDio,
      retryClient: apiDio,
      onSessionExpired: () {
        if (sl.isRegistered<AuthBloc>()) {
          sl<AuthBloc>().add(const AuthSessionExpired());
        }
      },
    ),
  );

  sl.registerSingleton<Dio>(apiDio);

  // Auth feature
  sl.registerLazySingleton<GoogleIdTokenProvider>(
    () => NativeGoogleIdTokenProvider(
      serverClientId: config.googleServerClientId,
    ),
  );
  sl.registerLazySingleton<AuthRemoteDataSource>(
    () => DioAuthRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(
      googleProvider: sl<GoogleIdTokenProvider>(),
      remoteDataSource: sl<AuthRemoteDataSource>(),
      tokenStorage: sl<TokenStorage>(),
    ),
  );
  sl.registerLazySingleton(() => SignInWithGoogleUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => RestoreSessionUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => SignOutUseCase(sl<AuthRepository>()));

  // Anthropometry feature
  sl.registerLazySingleton<AnthropometryRemoteDataSource>(
    () => DioAnthropometryRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<AnthropometryRepository>(
    () => AnthropometryRepositoryImpl(sl<AnthropometryRemoteDataSource>()),
  );
  sl.registerLazySingleton(
    () => GetBiometricSummaryUseCase(sl<AnthropometryRepository>()),
  );
  sl.registerLazySingleton(
    () => UpsertBiometricProfileUseCase(sl<AnthropometryRepository>()),
  );
  sl.registerLazySingleton(
    () => LogWeightUseCase(sl<AnthropometryRepository>()),
  );
  sl.registerLazySingleton(
    () => GetWeightHistoryUseCase(sl<AnthropometryRepository>()),
  );

  // Presentation BLoCs
  sl.registerLazySingleton<AuthBloc>(
    () => AuthBloc(
      restoreSession: sl<RestoreSessionUseCase>(),
      signInWithGoogle: sl<SignInWithGoogleUseCase>(),
      signOut: sl<SignOutUseCase>(),
      getBiometricSummary: sl<GetBiometricSummaryUseCase>(),
    ),
  );
  sl.registerFactory<OnboardingBloc>(
    () => OnboardingBloc(
      upsertBiometricProfile: sl<UpsertBiometricProfileUseCase>(),
    ),
  );
  sl.registerFactory<WeightLogBloc>(
    () => WeightLogBloc(
      logWeight: sl<LogWeightUseCase>(),
    ),
  );
}
