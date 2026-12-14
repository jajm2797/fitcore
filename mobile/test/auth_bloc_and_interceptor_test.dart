import 'dart:convert';
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/core/network/auth_interceptor.dart';
import 'package:fitcore_mobile/core/network/token_storage.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/entities/biometrics_entities.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/repositories/anthropometry_repository.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import 'package:fitcore_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:fitcore_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:fitcore_mobile/features/auth/domain/usecases/auth_usecases.dart';
import 'package:fitcore_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class InMemoryTokenStorage implements TokenStorage {
  String? access;
  String? refresh;

  @override
  Future<void> clearTokens() async {
    access = null;
    refresh = null;
  }

  @override
  Future<String?> readAccessToken() async {
    // Simulate real Android Keystore platform channel latency.
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return access;
  }

  @override
  Future<String?> readRefreshToken() async => refresh;

  @override
  Future<StoredTokens?> readTokens() async {
    if (access == null || refresh == null) return null;
    return StoredTokens(accessToken: access!, refreshToken: refresh!);
  }

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    access = accessToken;
    refresh = refreshToken;
  }
}

class FakeAuthRepository implements AuthRepository {
  Either<Failure, AuthUser> signInResult = const Left(CancelledFailure());
  Either<Failure, AuthUser?> restoreResult = const Right(null);
  int signOutCalls = 0;

  @override
  Future<Either<Failure, AuthUser?>> restoreSession() async => restoreResult;

  @override
  Future<Either<Failure, AuthUser>> signInWithGoogle() async => signInResult;

  @override
  Future<Either<Failure, Unit>> signOut() async {
    signOutCalls++;
    return const Right(unit);
  }
}

class FakeAnthropometryRepository implements AnthropometryRepository {
  Either<Failure, BiometricSummary> summaryResult =
      const Left(NotFoundFailure());
  Either<Failure, BiometricSummary> upsertResult =
      const Left(ServerFailure());
  Either<Failure, WeightLogEntry> logWeightResult =
      const Left(ServerFailure());
  Future<Either<Failure, BiometricSummary>> Function()? onGetSummary;
  Future<Either<Failure, WeightLogEntry>> Function(LogWeightParams params)?
      onLogWeight;

  @override
  Future<Either<Failure, BiometricSummary>> getBiometricSummary() async {
    if (onGetSummary != null) {
      return onGetSummary!();
    }
    return summaryResult;
  }

  @override
  Future<Either<Failure, List<WeightLogEntry>>> getWeightHistory({
    int limit = 30,
    int offset = 0,
  }) async =>
      const Right([]);

  @override
  Future<Either<Failure, WeightLogEntry>> logWeight(
    LogWeightParams params,
  ) async {
    if (onLogWeight != null) {
      return onLogWeight!(params);
    }
    return logWeightResult;
  }

  @override
  Future<Either<Failure, BiometricSummary>> upsertBiometricProfile(
    UpsertBiometricProfileParams params,
  ) async =>
      upsertResult;
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      _handler(options);
}

AuthUser sampleAuthUser() {
  return AuthUser(
    id: '01950000-0000-7000-8000-000000000001',
    email: 'carlos@fitcore.app',
    fullName: 'Carlos Mendoza',
    authProvider: 'google',
    createdAt: DateTime.utc(2026, 12, 10),
  );
}

BiometricSummary sampleBiometricSummary() {
  return BiometricSummary(
    profile: BiometricProfile(
      id: '01950000-0000-7000-8000-000000000010',
      userId: '01950000-0000-7000-8000-000000000001',
      birthDate: DateTime.utc(1996, 5, 20),
      biologicalSex: BiologicalSex.male,
      heightCm: 178,
      activityLevel: ActivityLevel.moderate,
      goalType: GoalType.loseFat,
      updatedAt: DateTime.utc(2026, 12, 10),
    ),
    latestWeight: WeightLogEntry(
      id: '01950000-0000-7000-8000-000000000020',
      userId: '01950000-0000-7000-8000-000000000001',
      weightKg: 80.0,
      recordedAt: DateTime.utc(2026, 12, 10),
    ),
    metrics: const MetabolicMetrics(
      ageYears: 30,
      bmi: 25.25,
      bmiCategory: BmiCategory.overweight,
      bmr: 1767.5,
      tdee: 2739.63,
      targetCalories: 2290,
      macros: MacroTargets(
        proteinGrams: 200,
        carbsGrams: 200,
        fatGrams: 76,
      ),
    ),
  );
}

void main() {
  group('AuthBloc', () {
    late FakeAuthRepository authRepo;
    late FakeAnthropometryRepository anthroRepo;
    late AuthBloc bloc;

    setUp(() {
      authRepo = FakeAuthRepository();
      anthroRepo = FakeAnthropometryRepository();
      bloc = AuthBloc(
        restoreSession: RestoreSessionUseCase(authRepo),
        signInWithGoogle: SignInWithGoogleUseCase(authRepo),
        signOut: SignOutUseCase(authRepo),
        getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
      );
    });

    tearDown(() async {
      await bloc.close();
    });

    test('emits AuthUnauthenticated when no stored session exists', () async {
      authRepo.restoreResult = const Right(null);

      bloc.add(const AuthSessionChecked());
      await expectLater(
        bloc.stream,
        emitsInOrder(const [
          AuthCheckingSession(),
          AuthUnauthenticated(),
        ]),
      );
    });

    test(
      'routes to AuthNeedsOnboarding when Google Sign-In succeeds and summary returns 404',
      () async {
        final user = sampleAuthUser();
        authRepo.signInResult = Right(user);
        anthroRepo.summaryResult = const Left(NotFoundFailure());

        bloc.add(const AuthGoogleSignInRequested());
        await expectLater(
          bloc.stream,
          emitsInOrder([
            const AuthSigningIn(),
            AuthNeedsOnboarding(user: user),
          ]),
        );
      },
    );

    test(
      'routes directly to AuthAuthenticated when user already has biometric summary',
      () async {
        final user = sampleAuthUser();
        final summary = sampleBiometricSummary();
        authRepo.signInResult = Right(user);
        anthroRepo.summaryResult = Right(summary);

        bloc.add(const AuthGoogleSignInRequested());
        await expectLater(
          bloc.stream,
          emitsInOrder([
            const AuthSigningIn(),
            AuthAuthenticated(user: user, summary: summary),
          ]),
        );
      },
    );

    test('clears session and emits AuthUnauthenticated on sign out', () async {
      bloc.add(const AuthSignOutRequested());
      await expectLater(
        bloc.stream,
        emits(const AuthUnauthenticated()),
      );
      expect(authRepo.signOutCalls, 1);
    });
  });

  group('AuthInterceptor single-flight refresh', () {
    test(
      'refreshes expired token once for concurrent 401 requests and replays all',
      () async {
        final storage = InMemoryTokenStorage()
          ..access = 'expired_access'
          ..refresh = 'valid_refresh';

        var refreshCalls = 0;

        final refreshDio = Dio(BaseOptions(baseUrl: 'https://api.fitcore.test'));
        refreshDio.httpClientAdapter = _StubAdapter((options) async {
          refreshCalls++;
          await Future<void>.delayed(const Duration(milliseconds: 25));
          return ResponseBody.fromString(
            jsonEncode({
              'access_token': 'fresh_access',
              'refresh_token': 'fresh_refresh',
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

        final apiDio = Dio(BaseOptions(baseUrl: 'https://api.fitcore.test'));
        apiDio.httpClientAdapter = _StubAdapter((options) async {
          final auth = options.headers['Authorization'];
          if (auth == 'Bearer fresh_access') {
            return ResponseBody.fromString(
              jsonEncode({'ok': true, 'path': options.path}),
              200,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }
          return ResponseBody.fromString(
            jsonEncode({
              'error': {'code': 'unauthorized', 'message': 'expired'},
            }),
            401,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

        apiDio.interceptors.add(
          AuthInterceptor(
            tokenStorage: storage,
            refreshClient: refreshDio,
            retryClient: apiDio,
          ),
        );

        final responses = await Future.wait([
          apiDio.get<Map<String, dynamic>>('/users/me'),
          apiDio.get<Map<String, dynamic>>('/biometrics/summary'),
          apiDio.get<Map<String, dynamic>>('/biometrics/weights'),
        ]);

        expect(refreshCalls, 1);
        expect(storage.access, 'fresh_access');
        expect(storage.refresh, 'fresh_refresh');
        for (final res in responses) {
          expect(res.statusCode, 200);
          expect(res.data?['ok'], isTrue);
        }
      },
    );

    test(
      'reuses already-rotated access token without hitting /auth/refresh when storage moved ahead',
      () async {
        final storage = InMemoryTokenStorage()
          ..access = 'fresh_access'
          ..refresh = 'fresh_refresh';

        var refreshCalls = 0;

        final refreshDio = Dio(BaseOptions(baseUrl: 'https://api.fitcore.test'));
        refreshDio.httpClientAdapter = _StubAdapter((options) async {
          refreshCalls++;
          throw StateError('Should not call /auth/refresh when token already rotated');
        });

        final apiDio = Dio(BaseOptions(baseUrl: 'https://api.fitcore.test'));
        apiDio.httpClientAdapter = _StubAdapter((options) async {
          final auth = options.headers['Authorization'];
          if (auth == 'Bearer fresh_access') {
            return ResponseBody.fromString(
              jsonEncode({'ok': true}),
              200,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }
          return ResponseBody.fromString(
            jsonEncode({
              'error': {'code': 'unauthorized', 'message': 'stale'},
            }),
            401,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

        apiDio.interceptors.add(
          AuthInterceptor(
            tokenStorage: storage,
            refreshClient: refreshDio,
            retryClient: apiDio,
          ),
        );

        final res = await apiDio.get<Map<String, dynamic>>(
          '/users/me',
          options: Options(headers: {'Authorization': 'Bearer stale_access'}),
        );

        expect(refreshCalls, 0);
        expect(res.statusCode, 200);
        expect(res.data?['ok'], isTrue);
      },
    );
  });
}
