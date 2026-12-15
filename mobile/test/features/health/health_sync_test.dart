import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/core/theme/app_theme.dart';
import 'package:fitcore_mobile/core/utils/timezone_provider.dart';
import 'package:fitcore_mobile/features/health/domain/entities/health_daily_metric.dart';
import 'package:fitcore_mobile/features/health/domain/repositories/health_metrics_repository.dart';
import 'package:fitcore_mobile/features/health/domain/services/health_connect_gateway.dart';
import 'package:fitcore_mobile/features/health/domain/usecases/sync_health_connect_usecase.dart';
import 'package:fitcore_mobile/features/health/presentation/bloc/health_sync_bloc.dart';
import 'package:fitcore_mobile/features/health/presentation/widgets/health_connect_sync_card.dart';

class _FakeTimezoneProvider implements TimezoneProvider {
  @override
  Future<String> getLocalTimezone() async => 'America/Caracas';
}

class _FakeHealthConnectGateway implements HealthConnectGateway {
  _FakeHealthConnectGateway(this.result);

  HealthConnectReadResult result;

  @override
  Future<HealthConnectReadResult> readDailyMetric(DateTime localDate) async {
    return result;
  }
}

class _FakeHealthMetricsRepository implements HealthMetricsRepository {
  final Map<String, HealthDailyMetric> store = <String, HealthDailyMetric>{};
  int upsertCalls = 0;

  @override
  Future<Either<Failure, HealthDailyMetric?>> getDailyMetric(
    DateTime localDate, {
    required String timezone,
  }) async {
    final key =
        '${localDate.year.toString().padLeft(4, '0')}-'
        '${localDate.month.toString().padLeft(2, '0')}-'
        '${localDate.day.toString().padLeft(2, '0')}';
    return Right(store[key]);
  }

  @override
  Future<Either<Failure, HealthDailyMetric>> upsertDailyMetric(
    HealthDailyMetric metric, {
    required String timezone,
  }) async {
    upsertCalls++;
    store[metric.metricDate] = metric;
    return Right(metric);
  }
}

void main() {
  group('HealthSyncBloc & HealthConnectSyncCard', () {
    test('handles Health Connect unavailable gracefully', () async {
      final gateway = _FakeHealthConnectGateway(
        const HealthConnectReadResult.unavailable(
          'Health Connect no está disponible en este dispositivo.',
        ),
      );
      final repo = _FakeHealthMetricsRepository();
      final tz = _FakeTimezoneProvider();

      final bloc = HealthSyncBloc(
        syncHealthConnect: SyncHealthConnectUseCase(
          gateway: gateway,
          repository: repo,
          timezoneProvider: tz,
        ),
        getDailyMetric: GetDailyHealthMetricUseCase(
          repository: repo,
          timezoneProvider: tz,
        ),
      );

      bloc.add(const HealthSyncTriggered());
      await expectLater(
        bloc.stream,
        emitsThrough(
          isA<HealthSyncState>()
              .having((s) => s.status, 'status', HealthSyncUiStatus.unavailable)
              .having((s) => s.message, 'message', isNotEmpty),
        ),
      );
      expect(repo.upsertCalls, 0);
      await bloc.close();
    });

    test('handles Health Connect permission denied gracefully', () async {
      final gateway = _FakeHealthConnectGateway(
        const HealthConnectReadResult.permissionDenied(
          'Permisos de Health Connect denegados.',
        ),
      );
      final repo = _FakeHealthMetricsRepository();
      final tz = _FakeTimezoneProvider();

      final bloc = HealthSyncBloc(
        syncHealthConnect: SyncHealthConnectUseCase(
          gateway: gateway,
          repository: repo,
          timezoneProvider: tz,
        ),
        getDailyMetric: GetDailyHealthMetricUseCase(
          repository: repo,
          timezoneProvider: tz,
        ),
      );

      bloc.add(const HealthSyncTriggered());
      await expectLater(
        bloc.stream,
        emitsThrough(
          isA<HealthSyncState>().having(
            (s) => s.status,
            'status',
            HealthSyncUiStatus.permissionDenied,
          ),
        ),
      );
      expect(repo.upsertCalls, 0);
      await bloc.close();
    });

    test('performs idempotent upsert sync and updates stored metric', () async {
      const firstMetric = HealthDailyMetric(
        metricDate: '2026-12-14',
        steps: 6200,
        activeCalories: 280,
        avgHeartRate: 68,
        sleepMinutes: 400,
      );
      const updatedMetric = HealthDailyMetric(
        metricDate: '2026-12-14',
        steps: 9420,
        activeCalories: 415,
        avgHeartRate: 70,
        sleepMinutes: 435,
      );

      final gateway = _FakeHealthConnectGateway(
        const HealthConnectReadResult.success(firstMetric),
      );
      final repo = _FakeHealthMetricsRepository();
      final tz = _FakeTimezoneProvider();

      final bloc = HealthSyncBloc(
        syncHealthConnect: SyncHealthConnectUseCase(
          gateway: gateway,
          repository: repo,
          timezoneProvider: tz,
        ),
        getDailyMetric: GetDailyHealthMetricUseCase(
          repository: repo,
          timezoneProvider: tz,
        ),
      );

      bloc.add(const HealthSyncTriggered());
      await expectLater(
        bloc.stream,
        emitsThrough(
          isA<HealthSyncState>()
              .having((s) => s.status, 'status', HealthSyncUiStatus.synced)
              .having((s) => s.metric?.steps, 'steps', 6200),
        ),
      );

      gateway.result = const HealthConnectReadResult.success(updatedMetric);
      bloc.add(const HealthSyncTriggered());
      await expectLater(
        bloc.stream,
        emitsThrough(
          isA<HealthSyncState>()
              .having((s) => s.status, 'status', HealthSyncUiStatus.synced)
              .having((s) => s.metric?.steps, 'steps', 9420),
        ),
      );

      expect(repo.upsertCalls, 2);
      expect(repo.store.length, 1);
      expect(repo.store['2026-12-14']?.steps, 9420);
      await bloc.close();
    });

    testWidgets('HealthConnectSyncCard renders synced metrics on tap', (
      tester,
    ) async {
      const metric = HealthDailyMetric(
        metricDate: '2026-12-14',
        steps: 9420,
        activeCalories: 415,
        avgHeartRate: 70,
        sleepMinutes: 435,
      );
      final gateway = _FakeHealthConnectGateway(
        const HealthConnectReadResult.success(metric),
      );
      final repo = _FakeHealthMetricsRepository();
      final tz = _FakeTimezoneProvider();

      final bloc = HealthSyncBloc(
        syncHealthConnect: SyncHealthConnectUseCase(
          gateway: gateway,
          repository: repo,
          timezoneProvider: tz,
        ),
        getDailyMetric: GetDailyHealthMetricUseCase(
          repository: repo,
          timezoneProvider: tz,
        ),
      );
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: BlocProvider<HealthSyncBloc>.value(
              value: bloc,
              child: const HealthConnectSyncCard(),
            ),
          ),
        ),
      );

      expect(find.text('Sincronizar reloj/anillo'), findsOneWidget);
      await tester.tap(find.text('Sincronizar'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('9420'), findsOneWidget);
      expect(find.text('415 kcal'), findsOneWidget);
      expect(find.text('70 lpm'), findsOneWidget);
      expect(find.text('7h 15m'), findsOneWidget);
    });
  });
}
