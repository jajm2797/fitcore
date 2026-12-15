import 'package:flutter/services.dart';
import 'package:health/health.dart';

import '../../domain/entities/health_daily_metric.dart';
import '../../domain/services/health_connect_gateway.dart';

/// Android Health Connect implementation using `package:health` with read-only permissions.
class HealthConnectGatewayImpl implements HealthConnectGateway {
  HealthConnectGatewayImpl({Health? health}) : _health = health ?? Health();

  final Health _health;

  static const List<HealthDataType> _readTypes = <HealthDataType>[
    HealthDataType.STEPS,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.HEART_RATE,
    HealthDataType.SLEEP_ASLEEP,
  ];

  static const List<HealthDataAccess> _readPermissions = <HealthDataAccess>[
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
  ];

  @override
  Future<HealthConnectReadResult> readDailyMetric(DateTime localDate) async {
    try {
      await _health.configure();
      final available = await _health.isHealthConnectAvailable();
      if (!available) {
        return const HealthConnectReadResult.unavailable(
          'Health Connect no está disponible en este dispositivo.',
        );
      }

      var hasPerms = await _health.hasPermissions(
        _readTypes,
        permissions: _readPermissions,
      );
      if (hasPerms != true) {
        hasPerms = await _health.requestAuthorization(
          _readTypes,
          permissions: _readPermissions,
        );
      }
      if (hasPerms != true) {
        return const HealthConnectReadResult.permissionDenied(
          'Permisos de Health Connect denegados.',
        );
      }

      final startOfDay = DateTime(
        localDate.year,
        localDate.month,
        localDate.day,
      );
      final endOfDay = startOfDay.add(const Duration(days: 1)).subtract(
            const Duration(milliseconds: 1),
          );

      final steps =
          await _health.getTotalStepsInInterval(startOfDay, endOfDay) ?? 0;

      final points = await _health.getHealthDataFromTypes(
        types: const <HealthDataType>[
          HealthDataType.ACTIVE_ENERGY_BURNED,
          HealthDataType.HEART_RATE,
          HealthDataType.SLEEP_ASLEEP,
        ],
        startTime: startOfDay,
        endTime: endOfDay,
      );

      double activeCalories = 0;
      double heartRateSum = 0;
      int heartRateCount = 0;
      int sleepMinutes = 0;

      for (final p in points) {
        final value = p.value;
        if (value is NumericHealthValue) {
          final numeric = value.numericValue.toDouble();
          switch (p.type) {
            case HealthDataType.ACTIVE_ENERGY_BURNED:
              activeCalories += numeric;
              break;
            case HealthDataType.HEART_RATE:
              heartRateSum += numeric;
              heartRateCount++;
              break;
            case HealthDataType.SLEEP_ASLEEP:
              sleepMinutes += numeric.round();
              break;
            default:
              break;
          }
        } else if (p.type == HealthDataType.SLEEP_ASLEEP) {
          sleepMinutes += p.dateTo.difference(p.dateFrom).inMinutes;
        }
      }

      final dateStr =
          '${localDate.year.toString().padLeft(4, '0')}-'
          '${localDate.month.toString().padLeft(2, '0')}-'
          '${localDate.day.toString().padLeft(2, '0')}';

      return HealthConnectReadResult.success(
        HealthDailyMetric(
          metricDate: dateStr,
          steps: steps.clamp(0, 250000),
          activeCalories:
              double.parse(activeCalories.clamp(0, 15000).toStringAsFixed(2)),
          avgHeartRate: heartRateCount > 0
              ? (heartRateSum / heartRateCount).round().clamp(30, 230)
              : null,
          sleepMinutes: sleepMinutes > 0 ? sleepMinutes.clamp(0, 1440) : null,
          sourceApp: 'health_connect',
          syncedAt: DateTime.now().toUtc(),
        ),
      );
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('unavailable') || code.contains('not_installed')) {
        return const HealthConnectReadResult.unavailable(
          'Health Connect no está disponible en este dispositivo.',
        );
      }
      if (code.contains('permission') || code.contains('denied')) {
        return const HealthConnectReadResult.permissionDenied(
          'Permisos de Health Connect denegados.',
        );
      }
      return HealthConnectReadResult.error(
        e.message ?? 'No se pudo leer Health Connect.',
      );
    } catch (_) {
      return const HealthConnectReadResult.error(
        'No se pudo leer Health Connect.',
      );
    }
  }
}
